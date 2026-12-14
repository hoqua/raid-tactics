// Static checks for the Lua projects. The game cannot be launched from here, so everything
// that would otherwise fail only in game is checked against the code and the client's API list:
// syntax, module boundaries, members used across libs, globals, widget methods, events, templates.
import { readFileSync } from 'node:fs';
import path from 'node:path';
import api from '../wow-api/forever.json' with { type: 'json' };
import {
  isRegistryAccess,
  parseLua,
  registryBindings,
  stringOf,
} from './lua.mjs';
import {
  ROOT,
  PURE_TYPES,
  SHARED_SCOPE,
  TYPE_RULES,
  addonOf,
  getProject,
  isLua,
  loadOrder,
  loadProjects,
} from './workspace.mjs';

const LUA_GLOBALS = [
  ...['_G', 'assert', 'error', 'getmetatable', 'ipairs', 'next', 'pairs'],
  ...[
    'pcall',
    'print',
    'rawequal',
    'rawget',
    'rawset',
    'select',
    'setmetatable',
  ],
  ...[
    'tonumber',
    'tostring',
    'type',
    'unpack',
    'xpcall',
    'math',
    'string',
    'table',
  ],
];
// Globals the client defines that the dumps do not list (constants and plain tables).
const CLIENT_GLOBALS = [
  ...['Enum', 'SlashCmdList', 'UISpecialFrames', 'SOUNDKIT'],
  ...['WOW_PROJECT_ID', 'WOW_PROJECT_CAMELOT', 'math.pi'],
];
const STRING_METHODS = [
  ...['byte', 'find', 'format', 'gmatch', 'gsub', 'len', 'lower'],
  ...['match', 'rep', 'reverse', 'sub', 'upper'],
];
// Methods of objects that are not widgets (timers) and keys that frame templates add.
const OTHER_MEMBERS = [
  ...['Cancel', 'TitleContainer', 'TitleText'],
  // PortraitFrameTemplate's corner portrait (SharedUIPanelTemplates.xml of the client's UI source)
  ...['PortraitContainer', 'portrait'],
  // sound kits of SOUNDKIT (SoundKitConstants.lua of the client's UI source)
  ...['IG_SPELLBOOK_OPEN', 'IG_SPELLBOOK_CLOSE', 'IG_ABILITY_PAGE_TURN'],
  ...['IG_CHARACTER_INFO_TAB', 'IG_QUEST_LIST_SELECT'],
  ...['SetBackdrop', 'SetBackdropColor', 'SetBackdropBorderColor'],
  // the tooltip's own method, missing from the dump and seen working in game (docs/FINDINGS.md)
  'SetSpellByID',
];

const clientGlobals = new Set([
  ...api.globals,
  ...LUA_GLOBALS,
  ...CLIENT_GLOBALS,
]);
const namespaces = new Set(
  api.globals
    .filter((name) => name.includes('.'))
    .map((name) => name.split('.')[0]),
);
const clientMembers = new Set([
  ...Object.values(api.widgetMethodsByType).flat(),
  ...STRING_METHODS,
  ...OTHER_MEMBERS,
]);
const events = new Set(api.events);
const templates = new Set(api.templates);

// The identifier a chain such as `a.b[c]:d()` starts from, if it starts from one.
function rootOf(node) {
  let current = node;
  while (
    current.type === 'MemberExpression' ||
    current.type === 'IndexExpression' ||
    current.type === 'CallExpression' ||
    current.type === 'StringCallExpression' ||
    current.type === 'TableCallExpression'
  ) {
    current = current.base;
  }
  return current.type === 'Identifier' ? current : undefined;
}

function analyse(file) {
  const source = readFileSync(path.join(ROOT, file), 'utf8');
  const facts = {
    file,
    problems: [],
    aliases: new Map(), // local name -> { kind, lib }
    own: [], // ns.lib names
    uses: [], // { lib, line }
    members: [], // { lib, member, line } read through a `use` alias
    defined: new Set(), // members this file adds to its own lib
    names: new Set(), // every member or key the file defines anywhere
    globalReads: [],
    globalWrites: [],
    namespaceMembers: [],
    memberRefs: [], // members of objects: widget methods and methods of our own objects
    events: [],
    templates: [],
  };
  let ast;
  try {
    ast = parseLua(source);
  } catch (error) {
    facts.problems.push({
      line: error.line ?? 1,
      message: `syntax: ${error.message}`,
    });
    return facts;
  }

  const line = (node) => node.loc.start.line;
  const problem = (node, message) =>
    facts.problems.push({ line: line(node), message });

  const bindings = registryBindings(ast);
  const bindingStatements = new Set(bindings.map((b) => b.statement));
  for (const binding of bindings) {
    facts.aliases.set(binding.alias, binding);
    (binding.kind === 'lib' ? facts.own : facts.uses).push(binding);
  }
  const aliasOf = (node) =>
    node.type === 'Identifier' && node.isLocal
      ? facts.aliases.get(node.name)
      : undefined;

  // A lib alias means the lib only while nothing else in the file carries the same name.
  const declare = (identifier) => {
    if (
      identifier?.type === 'Identifier' &&
      facts.aliases.has(identifier.name)
    ) {
      problem(
        identifier,
        `"${identifier.name}" is this file's name for a lib; pick another name`,
      );
    }
  };

  const defineMember = (target) => {
    if (target.type !== 'MemberExpression') return;
    facts.names.add(target.identifier.name);
    const alias = aliasOf(target.base);
    if (alias?.kind === 'lib') facts.defined.add(target.identifier.name);
    if (alias?.kind === 'use') {
      problem(
        target,
        `assigns to "${target.identifier.name}" of ${alias.lib}, another lib`,
      );
    }
  };

  const visit = (node) => {
    if (!node || typeof node !== 'object') return;
    if (Array.isArray(node)) return node.forEach(visit);

    switch (node.type) {
      case 'LocalStatement':
        if (!bindingStatements.has(node)) node.variables.forEach(declare);
        return bindingStatements.has(node) ? undefined : visit(node.init);
      case 'ForNumericStatement':
        declare(node.variable);
        visit([node.start, node.end, node.step]);
        return visit(node.body);
      case 'ForGenericStatement':
        node.variables.forEach(declare);
        visit(node.iterators);
        return visit(node.body);
      case 'AssignmentStatement': {
        for (const target of node.variables) {
          if (target.type === 'Identifier') {
            if (!target.isLocal) {
              facts.globalWrites.push({
                name: target.name,
                line: line(target),
              });
            } else if (facts.aliases.has(target.name)) {
              problem(target, `reassigns the lib alias "${target.name}"`);
            }
          } else {
            defineMember(target);
            if (!aliasOf(target.base)) visit(target.base);
            if (target.type === 'IndexExpression') visit(target.index);
          }
        }
        return visit(node.init);
      }
      case 'FunctionDeclaration': {
        const id = node.identifier;
        if (id?.type === 'Identifier') {
          if (!node.isLocal) {
            facts.globalWrites.push({ name: id.name, line: line(id) });
          } else {
            declare(id);
          }
        } else if (id?.type === 'MemberExpression') {
          defineMember(id);
          if (!aliasOf(id.base)) visit(id.base);
        }
        node.parameters.forEach(declare);
        return visit(node.body);
      }
      case 'TableKeyString':
        facts.names.add(node.key.name);
        return visit(node.value);
      case 'CallExpression': {
        const callee = node.base;
        if (callee.type === 'MemberExpression') {
          const event = stringOf(node.arguments[0]);
          if (callee.identifier.name === 'RegisterEvent' && event) {
            facts.events.push({ name: event, line: line(node) });
          }
        } else if (callee.name === 'CreateFrame') {
          const listed = stringOf(node.arguments[3]) ?? '';
          for (const template of listed.split(',')) {
            if (template.trim()) {
              facts.templates.push({ name: template.trim(), line: line(node) });
            }
          }
        }
        visit(callee);
        return visit(node.arguments);
      }
      case 'MemberExpression': {
        const member = node.identifier.name;
        const base = node.base;
        if (isRegistryAccess(node)) {
          // the binding statements themselves are not visited, so this is some other use
          problem(
            node,
            'reach the registry only as `local X = ns.use("name")` at the top level of the file',
          );
          return;
        }
        const alias = aliasOf(base);
        if (alias) {
          if (alias.kind === 'use') {
            facts.members.push({ lib: alias.lib, member, line: line(node) });
          }
          return;
        }
        const root = rootOf(base);
        const isGlobalRoot = root !== undefined && !root.isLocal;
        if (base === root && isGlobalRoot && namespaces.has(root.name)) {
          facts.namespaceMembers.push({
            name: `${root.name}.${member}`,
            line: line(node),
          });
        } else if (!(isGlobalRoot && root.name === 'Enum')) {
          // a method call, or a capitalised member, of some object: it has to exist somewhere
          if (node.indexer === ':' || /^[A-Z]/.test(member)) {
            facts.memberRefs.push({ name: member, line: line(node) });
          }
        }
        return visit(base);
      }
      case 'Identifier':
        if (!node.isLocal) {
          facts.globalReads.push({ name: node.name, line: line(node) });
        } else if (facts.aliases.has(node.name)) {
          problem(
            node,
            `use "${node.name}" only as ${node.name}.Member: a lib table is not passed around or copied`,
          );
        }
        return;
      default:
        for (const [key, value] of Object.entries(node)) {
          if (key !== 'loc' && key !== 'type') visit(value);
        }
    }
  };
  visit(ast.body);
  return facts;
}

// The client drops a malformed XML file without a word, and with it the template it declares.
// This is a check of nesting only, enough for the small templates libs carry.
function checkXml(file, report) {
  const source = readFileSync(path.join(ROOT, file), 'utf8').replaceAll(
    /<!--[\s\S]*?-->/g,
    '',
  );
  const open = [];
  for (const [, closing, name, selfClosing] of source.matchAll(
    /<(\/?)([\w:]+)(?:\s+[\w:]+="[^"<]*")*\s*(\/?)>/g,
  )) {
    if (selfClosing) continue;
    if (!closing) open.push(name);
    else if (open.pop() !== name)
      return report(
        `${file}: </${name}> does not close the element open before it`,
      );
  }
  if (open.length > 0) report(`${file}: <${open.pop()}> is never closed`);
  const tags = source.replaceAll(
    /<(\/?)([\w:]+)(?:\s+[\w:]+="[^"<]*")*\s*(\/?)>/g,
    '',
  );
  if (/[<>]/.test(tags)) report(`${file}: a tag is malformed`);
}

function checkBoundaries(project, projects, usedLibs, report) {
  if (!project.isApp && !project.type) {
    report(
      `${project.root}: folder must start with ${Object.keys(TYPE_RULES).join('-, ')}-`,
    );
  }
  for (const [lib, where] of usedLibs) {
    const target = projects.get(lib);
    if (!target || target.isApp) {
      report(`${where}: unknown lib "${lib}"`);
      continue;
    }
    if (target.scope !== SHARED_SCOPE && target.scope !== project.scope) {
      const own =
        project.scope === SHARED_SCOPE ? '' : `"${project.scope}" and `;
      report(
        `${where}: ${project.name} may use only libs of ${own}"${SHARED_SCOPE}", ` +
          `and "${lib}" belongs to "${target.scope}"`,
      );
    }
    const allowed = project.isApp ? undefined : TYPE_RULES[project.type];
    if (allowed && !allowed.includes(target.type)) {
      report(
        `${where}: a ${project.type} lib may use only ${allowed.join(', ')}, and "${lib}" is ${target.type}`,
      );
    }
  }
}

const projects = loadProjects();
const analysed = new Map(); // project name -> facts of its files
for (const project of projects.values()) {
  analysed.set(
    project.name,
    project.files
      .filter(isLua)
      .map((file) => analyse(path.join(project.root, 'src', file))),
  );
}
const exported = new Map(); // lib name -> members it defines
const ownNames = new Set(); // members and keys defined anywhere in the workspace
for (const [name, files] of analysed) {
  exported.set(name, new Set(files.flatMap((facts) => [...facts.defined])));
  for (const facts of files)
    facts.names.forEach((member) => ownNames.add(member));
}

function lint(project) {
  const problems = [];
  const report = (message) => problems.push(message);
  if (!project.hasEntry) {
    report(`${project.root}/src/${project.entry} is missing`);
  }

  const allowedWrites = project.isApp ? addonOf(project).savedVariables : [];
  const usedLibs = new Map();
  for (const facts of analysed.get(project.name)) {
    const at = (entry) => `${facts.file}:${entry.line}`;
    for (const problem of facts.problems)
      report(`${at(problem)}: ${problem.message}`);

    if (project.isApp && facts.own.length > 0) {
      report(`${facts.file}: an app is not a lib, it only uses libs`);
    }
    if (!project.isApp && !facts.own.some((own) => own.lib === project.name)) {
      report(`${facts.file}: missing \`local X = ns.lib("${project.name}")\``);
    }
    for (const own of facts.own) {
      if (!project.isApp && own.lib !== project.name) {
        report(`${at(own)}: ns.lib("${own.lib}") in a file of ${project.name}`);
      }
    }
    for (const use of facts.uses) {
      if (!usedLibs.has(use.lib)) usedLibs.set(use.lib, at(use));
    }
    for (const ref of facts.members) {
      if (ref.member.startsWith('_')) {
        report(`${at(ref)}: "${ref.member}" is private to ${ref.lib}`);
      } else if (
        exported.has(ref.lib) &&
        !exported.get(ref.lib).has(ref.member)
      ) {
        report(`${at(ref)}: ${ref.lib} has no member "${ref.member}"`);
      }
    }
    for (const write of facts.globalWrites) {
      const isSlash = project.isApp && /^SLASH_[A-Z0-9]+\d$/.test(write.name);
      if (!isSlash && !allowedWrites.includes(write.name)) {
        report(
          `${at(write)}: writes global "${write.name}" (missing \`local\`?)`,
        );
      }
    }
    if (PURE_TYPES.includes(project.type)) {
      for (const read of facts.globalReads) {
        if (!LUA_GLOBALS.includes(read.name)) {
          report(
            `${at(read)}: a ${project.type} lib is plain Lua and may not use the client's "${read.name}"`,
          );
        }
      }
    }
    for (const read of facts.globalReads) {
      if (!clientGlobals.has(read.name) && !namespaces.has(read.name)) {
        if (!allowedWrites.includes(read.name)) {
          report(`${at(read)}: unknown global "${read.name}"`);
        }
      }
    }
    for (const ref of facts.namespaceMembers) {
      if (!clientGlobals.has(ref.name))
        report(`${at(ref)}: the client has no ${ref.name}`);
    }
    for (const ref of facts.memberRefs) {
      if (!clientMembers.has(ref.name) && !ownNames.has(ref.name)) {
        report(
          `${at(ref)}: "${ref.name}" is neither a widget method nor defined in the workspace`,
        );
      }
    }
    for (const event of facts.events) {
      if (!events.has(event.name))
        report(`${at(event)}: unknown event "${event.name}"`);
    }
    for (const template of facts.templates) {
      if (!templates.has(template.name)) {
        report(`${at(template)}: unknown frame template "${template.name}"`);
      }
    }
  }
  for (const file of project.files.filter((name) => !isLua(name))) {
    checkXml(path.join(project.root, 'src', file), report);
  }
  checkBoundaries(project, projects, usedLibs, report);
  try {
    loadOrder(projects, project.name);
  } catch (error) {
    report(`${project.root}: ${error.message}`);
  }
  return problems;
}

const requested = process.argv[2];
const targets = requested
  ? [getProject(projects, requested)]
  : [...projects.values()];
const problems = targets.flatMap(lint);
for (const problem of problems) console.error(problem);
if (problems.length > 0) process.exit(1);
console.log(`lint ok: ${targets.map((project) => project.name).join(', ')}`);
