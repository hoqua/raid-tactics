// Parsing shared by the build and lint, so that both read a file's dependencies the same way.
import luaparse from 'luaparse';

// Throws a SyntaxError with `line` on invalid Lua 5.1.
export function parseLua(source) {
  return luaparse.parse(source, {
    luaVersion: '5.1',
    locations: true,
    scope: true,
  });
}

export const stringOf = (node) =>
  node?.type === 'StringLiteral' ? node.raw.slice(1, -1) : undefined;

// `ns.lib` or `ns.use`
export function isRegistryAccess(node) {
  return (
    node?.type === 'MemberExpression' &&
    node.base.type === 'Identifier' &&
    node.base.name === 'ns' &&
    (node.identifier.name === 'lib' || node.identifier.name === 'use')
  );
}

// The only form in which a file may reach the registry: a statement at the top level of the file,
// `local Alias = ns.lib("name")` or `local Alias = ns.use("name")`, with the name written out.
// Anything else cannot be followed by the build, so lint rejects it.
export function registryBindings(ast) {
  const bindings = [];
  for (const statement of ast.body) {
    if (statement.type !== 'LocalStatement') continue;
    if (statement.variables.length !== 1 || statement.init.length !== 1)
      continue;
    const call = statement.init[0];
    if (call.type !== 'CallExpression' || !isRegistryAccess(call.base))
      continue;
    const lib = stringOf(call.arguments[0]);
    if (call.arguments.length !== 1 || lib === undefined) continue;
    bindings.push({
      kind: call.base.identifier.name,
      lib,
      alias: statement.variables[0].name,
      statement,
      line: statement.loc.start.line,
    });
  }
  return bindings;
}
