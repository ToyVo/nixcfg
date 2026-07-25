import type { OnePasswordItem, VaultItem } from "./types.ts";

/**
 * Run a command and return stdout. Throws on non-zero exit.
 */
function run(cmd: string[]): string {
  const result = Bun.spawnSync(cmd, { stdout: "pipe", stderr: "pipe" });
  if (result.exitCode !== 0) {
    throw new Error(
      result.stderr.toString().trim() || `Command failed: ${cmd[0]}`,
    );
  }
  return result.stdout.toString();
}

/**
 * Check if 1Password CLI is authenticated
 */
export function isAuthenticated(): boolean {
  return (
    Bun.spawnSync(["op", "whoami"], { stdout: "ignore", stderr: "ignore" })
      .exitCode === 0
  );
}

/**
 * List all items in a vault
 */
export function listItems(
  vaultName: string,
): Array<{ id: string; name: string }> {
  const output = run([
    "op",
    "item",
    "list",
    "--vault",
    vaultName,
    "--format",
    "json",
  ]);

  const items = JSON.parse(output);
  return items.map((item: any) => ({
    id: item.id,
    name: item.title,
  }));
}

/**
 * Get full item details
 */
export function getItem(itemId: string): VaultItem | null {
  try {
    const output = run(["op", "item", "get", itemId, "--format", "json"]);

    const raw = JSON.parse(output);
    return parseItem(raw);
  } catch (error) {
    console.error(`Failed to get item ${itemId}:`, error);
    return null;
  }
}

/**
 * Parse 1Password JSON response
 */
function parseItem(raw: OnePasswordItem): VaultItem {
  const username = raw.fields?.find(
    (f) => f.label === "username" || f.id === "username",
  )?.value;
  const password = raw.fields?.find(
    (f) => f.label === "password" || f.id === "password",
  )?.value;

  return {
    id: raw.id,
    name: raw.title,
    username,
    password,
    url: raw.urls?.[0]?.href,
    modifiedAt: raw.updated_at ? new Date(raw.updated_at) : new Date(),
    source: "1password",
  };
}

/**
 * Create a new item in 1Password
 */
export function createItem(vaultName: string, item: VaultItem): boolean {
  try {
    const args = [
      "op",
      "item",
      "create",
      "--vault",
      vaultName,
      "--category=login",
      `--title=${item.name}`,
    ];
    if (item.username) {
      args.push(`username=${item.username}`);
    }
    if (item.password) {
      args.push(`password=${item.password}`);
    }
    if (item.url) {
      args.push(`url=${item.url}`);
    }

    run(args);
    return true;
  } catch (error) {
    console.error(`Failed to create item in 1Password:`, error);
    return false;
  }
}

/**
 * Update an existing item in 1Password
 */
export function updateItem(itemId: string, item: VaultItem): boolean {
  try {
    // 1Password CLI doesn't have a direct update command
    // We'll need to delete and recreate or use edit
    // For simplicity, delete and recreate
    run(["op", "item", "delete", itemId]);
    return createItem(
      (item as { vaultName?: string }).vaultName ?? "Work",
      item,
    );
  } catch (error) {
    console.error(`Failed to update item in 1Password:`, error);
    return false;
  }
}
