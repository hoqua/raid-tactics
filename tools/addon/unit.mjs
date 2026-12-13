// Runs the unit tests of libraries that are plain Lua: every libs/*/*/test/*.lua, each file in a
// fresh Lua VM that holds the registry, the library and the libraries it uses, and nothing of the
// game. A library that needs the client is tested by the mock-client scenarios instead.
// The VM is Lua 5.4 and the game is 5.1; lint keeps 5.2+ syntax out of the sources.
import { existsSync, globSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { LuaFactory } from 'wasmoon';
import {
  ROOT,
  getProject,
  isLua,
  loadOrder,
  loadProjects,
} from './workspace.mjs';

const projects = loadProjects();
const requested = process.argv[2];
if (requested) getProject(projects, requested); // an unknown name is an error, not an empty run
let failed = 0;

for (const project of projects.values()) {
  if (requested && project.name !== requested) continue;
  const testDir = path.join(ROOT, project.root, 'test');
  if (!existsSync(testDir)) continue;
  const sources = [...loadOrder(projects, project.name), project.name]
    .map((name) => getProject(projects, name))
    .flatMap((lib) =>
      lib.files
        .filter(isLua)
        .map((file) => path.join(ROOT, lib.root, 'src', file)),
    );
  for (const test of globSync('*.lua', { cwd: testDir }).sort()) {
    const lua = await new LuaFactory().createEngine({ enableProxy: false });
    try {
      lua.global.set(
        '__sources',
        [path.join(import.meta.dirname, 'kernel.lua'), ...sources].join('\n'),
      );
      lua.global.set('__test', path.join(testDir, test));
      lua.global.set('__read', (file) => readFileSync(file, 'utf8'));
      const report = await lua.doString(
        readFileSync(
          path.join(import.meta.dirname, 'unit/harness.lua'),
          'utf8',
        ),
      );
      const [summary, ...failures] = report.split('\n---\n');
      if (failures.length > 0) {
        failed += failures.length;
        console.error(failures.join('\n'));
      }
      console.log(
        `unit ${failures.length > 0 ? 'FAILED' : 'ok'}: ${project.name} ${test}, ${summary}`,
      );
    } finally {
      lua.global.close();
    }
  }
}
if (failed > 0) process.exit(1);
