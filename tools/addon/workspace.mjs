// Reads the workspace from its folders, with no per-project config:
// an app is apps/<name>, a lib is libs/<scope>/<type>-<name>, and a project depends on
// whatever its Lua takes with `ns.use("...")`.
import { existsSync, globSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { parseLua, registryBindings } from './lua.mjs';

export const ROOT = path.resolve(import.meta.dirname, '../..');

// Libs under libs/shared may be used by anyone; libs under libs/<app> only by that app and each other.
export const SHARED_SCOPE = 'shared';

// What a lib of each type may depend on: dependencies point one way, from features down to utils.
// An app may depend on any type.
export const TYPE_RULES = {
  utils: ['utils'],
  domain: ['domain', 'utils'],
  'data-access': ['data-access', 'domain', 'utils'],
  ui: ['ui', 'utils'],
  feature: ['feature', 'ui', 'data-access', 'domain', 'utils'],
};

// Types that must stay plain Lua, with no client API, so that their rules can run and be tested outside the game.
export const PURE_TYPES = ['domain'];

// Files of a project in the order the game loads them: everything under src/lib by path,
// then the entry point (index.lua of a lib, main.lua of an app). Besides Lua a lib may hold XML,
// for the few things the client takes only from XML, such as a template with scripts on a scene actor.
function sourceFiles(root, entry) {
  const source = path.join(ROOT, root, 'src');
  const inner = globSync('lib/**/*.{lua,xml}', { cwd: source }).sort();
  return [...inner, entry].filter((file) =>
    existsSync(path.join(source, file)),
  );
}

export const isLua = (file) => file.endsWith('.lua');

// The libs a project's files bind with `local X = ns.use("name")`. A file that does not parse
// contributes nothing here; lint reports its syntax error.
function usedLibs(root, files) {
  const used = new Set();
  for (const file of files.filter(isLua)) {
    const source = readFileSync(path.join(ROOT, root, 'src', file), 'utf8');
    let ast;
    try {
      ast = parseLua(source);
    } catch {
      continue;
    }
    for (const binding of registryBindings(ast)) {
      if (binding.kind === 'use') used.add(binding.lib);
    }
  }
  return [...used].sort();
}

const folders = (pattern) =>
  globSync(pattern, { cwd: ROOT, withFileTypes: true })
    .filter((entry) => entry.isDirectory())
    .map((entry) =>
      path.relative(ROOT, path.join(entry.parentPath, entry.name)),
    )
    .sort();

export function loadProjects() {
  const projects = new Map();
  const add = (project, entry) => {
    project.entry = entry;
    project.files = sourceFiles(project.root, entry);
    project.hasEntry = project.files.includes(entry);
    project.deps = usedLibs(project.root, project.files);
    projects.set(project.name, project);
  };
  for (const root of folders('apps/*')) {
    const name = path.basename(root);
    add({ name, root, isApp: true, scope: name }, 'main.lua');
  }
  for (const root of folders('libs/*/*')) {
    const [, scope, folder] = root.split(path.sep);
    const type = Object.keys(TYPE_RULES).find((prefix) =>
      folder.startsWith(`${prefix}-`),
    );
    add(
      { name: `${scope}-${folder}`, root, isApp: false, scope, type },
      'index.lua',
    );
  }
  return projects;
}

export function getProject(projects, name) {
  const project = projects.get(name);
  if (!project) {
    throw new Error(
      `Unknown project "${name}". Known: ${[...projects.keys()].join(', ')}`,
    );
  }
  return project;
}

// The app named on the command line, or every app when none is named.
export function appsFor(projects, name) {
  if (name) {
    const app = getProject(projects, name);
    if (!app.isApp) throw new Error(`${name} is a library, not an app`);
    return [app];
  }
  return [...projects.values()].filter((project) => project.isApp);
}

// Libraries an app needs, dependencies first.
export function loadOrder(projects, appName) {
  const order = [];
  const state = new Map();
  const visit = (name, trail) => {
    if (state.get(name) === 'done') return;
    if (state.get(name) === 'visiting') {
      throw new Error(`Dependency cycle: ${[...trail, name].join(' -> ')}`);
    }
    state.set(name, 'visiting');
    for (const dep of getProject(projects, name).deps) {
      visit(dep, [...trail, name]);
    }
    state.set(name, 'done');
    if (name !== appName) order.push(name);
  };
  visit(appName, []);
  return order;
}

// The header of the app's .toc: its file name is the addon's folder name in the game.
export function addonOf(project) {
  const tocs = globSync('*.toc', { cwd: path.join(ROOT, project.root) });
  if (tocs.length !== 1) {
    throw new Error(
      `${project.root} must hold exactly one .toc header, found ${tocs.length}`,
    );
  }
  const header = readFileSync(path.join(ROOT, project.root, tocs[0]), 'utf8');
  // globals the .toc names and the client reads or writes by name: saved variables and the
  // function behind the addon-compartment button
  const saved = [
    ...header.matchAll(
      /^## (?:SavedVariables\w*|AddonCompartmentFunc\w*):\s*(.+)$/gm,
    ),
  ]
    .flatMap((match) => match[1].split(','))
    .map((name) => name.trim())
    .filter(Boolean);
  return {
    name: path.basename(tocs[0], '.toc'),
    header,
    savedVariables: saved,
  };
}

export const distOf = (project) => path.join(ROOT, 'dist/apps', project.name);
