// Assembles an app and the libs it depends on into a folder the game can load:
// dist/apps/<app>/<AddonName>/ with the registry first, libs in dependency order, the app last.
import { cpSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import {
  ROOT,
  addonOf,
  appsFor,
  distOf,
  getProject,
  loadOrder,
  loadProjects,
} from './workspace.mjs';

export const MARKER = '.built-from-monorepo';

export function build(appName) {
  const projects = loadProjects();
  const app = getProject(projects, appName);
  if (!app.isApp) throw new Error(`${appName} is a library; build an app`);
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
  const copy = (project, folder) => {
    for (const file of project.files) {
      const target = path.join(folder, file);
      mkdirSync(path.dirname(path.join(out, target)), { recursive: true });
      cpSync(
        path.join(ROOT, project.root, 'src', file),
        path.join(out, target),
      );
      listed.push(target);
    }
  };
  for (const lib of libs) copy(lib, path.join('libs', lib.name));
  copy(app, 'app');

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
    console.log(`${path.relative(ROOT, out)}: ${files.length} Lua files`);
  }
}
