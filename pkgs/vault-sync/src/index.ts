#!/usr/bin/env bun
import { syncVaults } from "./sync.ts";
import type { CliOptions } from "./types.ts";

// Parse CLI arguments
function parseArgs(): CliOptions {
  const args = Bun.argv.slice(2);
  const options: CliOptions = {
    dryRun: false,
    protonVault: "Work",
    onePasswordVault: "Employee",
  };

  for (let i = 0; i < args.length; i++) {
    switch (args[i]) {
      case "--dry-run":
        options.dryRun = true;
        break;
      case "--proton-vault":
        options.protonVault = args[++i];
        break;
      case "--1password-vault":
        options.onePasswordVault = args[++i];
        break;
      case "--help":
        console.log(`Usage: vault-sync [options]

Options:
  --dry-run                 Show actions without executing
  --proton-vault <name>     Proton Pass vault name (default: Work)
  --1password-vault <name>  1Password vault name (default: Employee)
  --help                    Show this help message
`);
        process.exit(0);
        break;
      default:
        console.error(`Unknown option: ${args[i]}`);
        process.exit(1);
    }
  }

  return options;
}

syncVaults(parseArgs()).then((exitCode) => {
  process.exit(exitCode);
});
