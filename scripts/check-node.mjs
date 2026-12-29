import { readFileSync } from "fs";
import { join, dirname } from "path";
import { fileURLToPath } from "url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const pkg = JSON.parse(
  readFileSync(join(__dirname, "..", "package.json"), "utf8")
);

const required = pkg.engines?.node;
if (!required) {
  console.error("No 'engines.node' field found in package.json");
  process.exit(1);
}

const major = Number.parseInt(process.version.slice(1), 10);
const requiredMajor = Number.parseInt(required.replace(/[^\d]/g, ""), 10);

if (major < requiredMajor) {
  console.error(
    `\n  Node.js v${requiredMajor}+ is required. You are using ${process.version}.\n\n` +
      `  Install it with your version manager:\n\n` +
      `    nvm:   nvm install ${requiredMajor} && nvm use ${requiredMajor}\n` +
      `    fnm:   fnm install ${requiredMajor} && fnm use ${requiredMajor}\n` +
      `    asdf:  asdf install nodejs ${requiredMajor} && asdf local nodejs ${requiredMajor}\n\n`
  );
  process.exit(1);
}

console.log(`  Node ${process.version} - OK`);
