// Runs a built addon outside the game: loads its files in .toc order into a Lua VM with a mock client
// (smoke/wow-mock.lua), then plays the app's scenario (every apps/<app>/smoke/*.lua, each in its own VM). Any Lua error fails the test.
// This catches what lint cannot: load order, nil calls, broken wiring between libs.
// It does not show that anything looks right in the game: the VM is Lua 5.4 and the client is a mock.
import { globSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { LuaFactory } from 'wasmoon';
import api from '../wow-api/forever.json' with { type: 'json' };
import { build } from './build.mjs';
import { ROOT, appsFor, loadProjects } from './workspace.mjs';

async function run(app) {
  const { addon, out: built } = build(app.name);
  const scenarioDir = path.join(ROOT, app.root, 'smoke');
  const scenarios = globSync('*.lua', { cwd: scenarioDir }).sort();
  if (scenarios.length === 0) {
    throw new Error(`${app.root}/smoke has no scenario`);
  }

  const files = readFileSync(path.join(built, `${addon.name}.toc`), 'utf8')
    .split('\n')
    .map((line) => line.trim())
    .filter((line) => line && !line.startsWith('#'))
    .map((line) => line.replaceAll('\\', '/'));

  // The mock does not read XML; it only needs to know which templates the addon declares.
  const templates = files
    .filter((file) => file.endsWith('.xml'))
    .flatMap((file) => [
      ...readFileSync(path.join(built, file), 'utf8').matchAll(
        /<\w+ name="([^"]+)"[^>]*virtual="true"/g,
      ),
    ])
    .map((match) => match[1]);

  // every scenario gets a fresh VM, so one cannot leave state behind for the next
  for (const scenario of scenarios) {
    const lua = await new LuaFactory().createEngine({ enableProxy: false });
    try {
      lua.global.set('__widgetMethodsByType', api.widgetMethodsByType);
      lua.global.set('__addon', addon.name);
      lua.global.set('__scenario', scenario);
      lua.global.set(
        '__scenarioSource',
        readFileSync(path.join(scenarioDir, scenario), 'utf8'),
      );
      lua.global.set(
        '__files',
        files.filter((file) => file.endsWith('.lua')).join('\n'),
      );
      lua.global.set('__templates', templates.join('\n'));
      lua.global.set('__read', (file) =>
        readFileSync(path.join(built, file), 'utf8'),
      );
      await lua.doString(
        readFileSync(
          path.join(import.meta.dirname, 'smoke/wow-mock.lua'),
          'utf8',
        ),
      );
      const report = await lua.doString(`
        local files = {}
        for file in __files:gmatch("[^\\n]+") do files[#files + 1] = file end
        Mock.Load(__addon, files, __read)
        local scenario, err = load(__scenarioSource, "@" .. __scenario)
        if not scenario then
          Mock.errors[#Mock.errors + 1] = err
        else
          local ok, failure = xpcall(scenario, debug.traceback)
          if not ok then Mock.errors[#Mock.errors + 1] = "scenario: " .. tostring(failure) end
        end
        __notes = table.concat(Mock.printed, "\\n") .. "\\n" .. table.concat(Mock.notes, "\\n")
        return table.concat(Mock.errors, "\\n---\\n")
      `);
      if (process.argv.includes('--verbose'))
        console.log(lua.global.get('__notes'));
      if (report) {
        console.error(report);
        process.exitCode = 1;
        continue;
      }
      console.log(
        `smoke ok: ${addon.name}, ${files.length} files, scenario ${scenario} passed`,
      );
    } finally {
      lua.global.close();
    }
  }
}

const requested = process.argv.slice(2).find((arg) => !arg.startsWith('--'));
for (const app of appsFor(loadProjects(), requested)) await run(app);
