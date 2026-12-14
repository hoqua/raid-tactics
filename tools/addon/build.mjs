// Assembles an app and the libs it depends on into a folder the game can load:
// dist/apps/<app>/<AddonName>/ with the registry first, libs in dependency order, the app last.
import {
  cpSync,
  existsSync,
  globSync,
  mkdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import path from 'node:path';
import {
  ROOT,
  addonOf,
  appsFor,
  distOf,
  getProject,
  isLua,
  loadOrder,
  loadProjects,
} from './workspace.mjs';

export const MARKER = '.built-from-monorepo';

export function build(appName) {
  const projects = loadProjects();
  const app = getProject(projects, appName);
  const libs = loadOrder(projects, appName).map((name) =>
    getProject(projects, name),
  );
  for (const project of [...libs, app]) {
    if (!project.hasEntry) {
      throw new Error(`${project.root}/src/${project.entry} is missing`);
    }
  }
  const addon = addonOf(app);
  const out = path.join(distOf(app), addon.name);
  rmSync(distOf(app), { recursive: true, force: true });
  mkdirSync(out, { recursive: true });

  const listed = ['kernel.lua'];
  cpSync(
    path.join(import.meta.dirname, 'kernel.lua'),
    path.join(out, 'kernel.lua'),
  );
  // Names declared in XML are global to the client, so each addon gets its own: @ADDON@ in XML
  // becomes the addon's name, which Lua knows as the first value of `...`.
  const copy = (project, folder) => {
    for (const file of project.files) {
      const target = path.join(folder, file);
      const from = path.join(ROOT, project.root, 'src', file);
      mkdirSync(path.dirname(path.join(out, target)), { recursive: true });
      if (isLua(file)) {
        cpSync(from, path.join(out, target));
      } else {
        writeFileSync(
          path.join(out, target),
          readFileSync(from, 'utf8').replaceAll('@ADDON@', addon.name),
        );
      }
      listed.push(target);
    }
  };
  for (const lib of libs) copy(lib, path.join('libs', lib.name));
  copy(app, 'app');
  // Textures a project keeps in its art/ folder go into one art/ folder of the addon, which the
  // client reads as Interface\\AddOns\\<addon>\\art\\<name>. They are not listed in the .toc.
  for (const project of [...libs, app]) {
    const art = path.join(ROOT, project.root, 'art');
    for (const file of globSync('*.tga', { cwd: art })) {
      const target = path.join(out, 'art', file);
      if (existsSync(target)) {
        throw new Error(`two projects of ${appName} have art/${file}`);
      }
      mkdirSync(path.join(out, 'art'), { recursive: true });
      cpSync(path.join(art, file), target);
    }
  }

  const toc = [
    addon.header.trimEnd(),
    '',
    ...listed.map((file) => file.split(path.sep).join('\\')),
    '',
  ].join('\n');
  writeFileSync(path.join(out, `${addon.name}.toc`), toc);
  writeFileSync(
    path.join(out, MARKER),
    `Built from the ${appName} app of the raid-tactics monorepo. Edit the sources there, not here.\n`,
  );
  return { out, addon, files: listed };
}

if (import.meta.main) {
  for (const app of appsFor(loadProjects(), process.argv[2])) {
    const { out, files } = build(app.name);
    console.log(`${path.relative(ROOT, out)}: ${files.length} files`);
  }
}
