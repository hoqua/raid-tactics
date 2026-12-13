// Builds an app and copies the addon into the game's AddOns folder. Never launches or touches the game itself.
// A folder that this tool did not create is left alone unless --force is given.
import { cpSync, existsSync, readFileSync, rmSync } from 'node:fs';
import path from 'node:path';
import { MARKER, build } from './build.mjs';
import { ROOT, appsFor, loadProjects } from './workspace.mjs';

const DEFAULT_ADDONS_DIR =
  '/Applications/World of Warcraft/_forever_/Interface/AddOns';

function addonsDir() {
  if (process.env.WOW_ADDONS_DIR) return process.env.WOW_ADDONS_DIR;
  const envFile = path.join(ROOT, '.local.env');
  if (existsSync(envFile)) {
    const line = readFileSync(envFile, 'utf8').match(/^WOW_ADDONS_DIR=(.+)$/m);
    if (line) return line[1].trim();
  }
  return DEFAULT_ADDONS_DIR;
}

const [appName, ...flags] = process.argv.slice(2);
if (!appName)
  throw new Error('Name the app to install, e.g. `pnpm to-game probe`');
const [app] = appsFor(loadProjects(), appName);
const { addon, out: built } = build(app.name);
const target = path.join(addonsDir(), addon.name);

if (!existsSync(path.dirname(target))) {
  throw new Error(
    `AddOns folder not found: ${path.dirname(target)}. Set WOW_ADDONS_DIR in .local.env`,
  );
}
if (
  existsSync(target) &&
  !existsSync(path.join(target, MARKER)) &&
  !flags.includes('--force')
) {
  throw new Error(
    `${target} exists and was not installed by this tool. Check it, then rerun with --force to replace it.`,
  );
}

rmSync(target, { recursive: true, force: true });
cpSync(built, target, { recursive: true });
console.log(
  `Installed ${addon.name} to ${target}\n` +
    'Changed Lua is picked up by /reload; new files or a changed .toc need a full client restart.',
);
