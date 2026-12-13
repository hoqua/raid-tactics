// Refreshes tools/wow-api/forever.json: the names the WoW Forever client exposes to addons.
// Lint checks every global, widget method, event and frame template against this list,
// because the game cannot be launched from here and a misspelt API name only fails in game.
// Source: generated dumps of the client in Ketho/BlizzardInterfaceResources, branch `forever`.
import { writeFile } from 'node:fs/promises';
import path from 'node:path';
import luaparse from 'luaparse';

const BASE =
  'https://raw.githubusercontent.com/Ketho/BlizzardInterfaceResources/forever/Resources';
const OUT = path.join(import.meta.dirname, 'forever.json');

async function dump(name) {
  const response = await fetch(`${BASE}/${name}.lua`);
  if (!response.ok) throw new Error(`${name}.lua: HTTP ${response.status}`);
  return response.text();
}

const matches = (text, pattern) =>
  [...text.matchAll(pattern)].map((match) => match[1]);
const unique = (names) => [...new Set(names)].sort();

function widgetMethodsByType(source) {
  const ast = luaparse.parse(source, { encodingMode: 'pseudo-latin1' });
  const types = new Map();
  for (const { key, value } of ast.body[0].init[0].fields) {
    const names = (field) =>
      value.fields
        .find(({ key }) => key.name === field)
        .value.fields.map(({ value }) => value.value);
    const inherits = names('inherits').map((parent) =>
      // WidgetAPI lists Region as its own parent; WidgetHierarchy.png shows ScriptRegion.
      key.name === 'Region' && parent === 'Region' ? 'ScriptRegion' : parent,
    );
    types.set(key.name, { inherits, methods: names('methods') });
  }

  function resolve(name) {
    const { inherits, methods } = types.get(name);
    return unique([...inherits.flatMap(resolve), ...methods]);
  }
  return Object.fromEntries(
    [...types.keys()].map((name) => [name, resolve(name)]),
  );
}

const [globalApi, frameXml, frames, widgetApi, events, templates] =
  await Promise.all(
    ['GlobalAPI', 'FrameXML', 'Frames', 'WidgetAPI', 'Events', 'Templates'].map(
      dump,
    ),
  );

const listed = /^\t"([^"]+)",$/gm;
const api = {
  source: `${BASE} (fetched ${new Date().toISOString().slice(0, 10)})`,
  // Plain names and namespaced ones ("C_Map.GetMapInfo") from the client and from Blizzard's own Lua.
  globals: unique([
    ...matches(globalApi, listed),
    ...matches(frameXml, listed),
    ...matches(frames, listed),
  ]),
  widgetMethodsByType: widgetMethodsByType(widgetApi),
  events: unique(matches(events, /^\t\t"([A-Z0-9_]+)",$/gm)),
  templates: unique(matches(templates, /^\t\["([^"]+)"\] = /gm)),
};

await writeFile(OUT, JSON.stringify(api));
console.log(
  `forever.json: ${api.globals.length} globals, ${Object.keys(api.widgetMethodsByType).length} widget types, ` +
    `${api.events.length} events, ${api.templates.length} templates`,
);
