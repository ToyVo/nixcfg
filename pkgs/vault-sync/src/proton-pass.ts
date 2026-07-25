import type { VaultItem } from "./types.ts";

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
 * Check if Proton Pass CLI is authenticated
 */
export function isAuthenticated(): boolean {
  return (
    Bun.spawnSync(["pass-cli", "test"], { stdout: "ignore", stderr: "ignore" })
      .exitCode === 0
  );
}

/**
 * List all items in a vault
 */
export function listItems(
  vaultName: string,
): Array<{ id: string; name: string }> {
  const output = run(["pass-cli", "item", "list", "--vault-name", vaultName]);

  const items: Array<{ id: string; name: string }> = [];
  const lines = output.split("\n");

  for (const line of lines) {
    // Match: - [ID]: Name (state=Active)
    const match = line.match(/^-\s*\[([^\]]+)\]:\s*(.+?)\s*(?:\([^)]*\))?\s*$/);
    if (match) {
      items.push({ id: match[1], name: match[2].trim() });
    }
  }

  return items;
}

/**
 * Get full item details
 */
export function getItem(vaultName: string, itemId: string): VaultItem | null {
  try {
    const output = run([
      "pass-cli",
      "item",
      "view",
      "--vault-name",
      vaultName,
      "--item-id",
      itemId,
    ]);

    return parseItemView(output, itemId);
  } catch (error) {
    console.error(`Failed to get item ${itemId}:`, error);
    return null;
  }
}

/**
 * Parse the output of `pass-cli item view`
 */
function parseItemView(output: string, id: string): VaultItem {
  const lines = output.split("\n");
  let name = "";
  let username: string | undefined;
  let password: string | undefined;
  let url: string | undefined;
  let notes: string | undefined;
  let inNotes = false;

  for (const line of lines) {
    // Title
    const titleMatch = line.match(/^- Title:\s*(.+)$/);
    if (titleMatch) {
      name = titleMatch[1].trim();
      continue;
    }

    // Username
    const usernameMatch = line.match(/^ - Username:\s*(.+)$/);
    if (usernameMatch) {
      username = usernameMatch[1].trim();
      continue;
    }

    // Password
    const passwordMatch = line.match(/^ - Password:\s*(.+)$/);
    if (passwordMatch) {
      password = passwordMatch[1].trim();
      continue;
    }

    // URL
    const urlMatch = line.match(/^ - URLS\s*$/i);
    if (urlMatch) {
      inNotes = false;
      continue;
    }
    const urlValueMatch = line.match(/^   - (https?:\/\/\S+)$/);
    if (urlValueMatch && !url) {
      url = urlValueMatch[1].trim();
      continue;
    }

    // Notes section
    if (line.includes("Notes:")) {
      inNotes = true;
      continue;
    }
    if (inNotes && line.startsWith(" - ")) {
      notes = line.replace(/^ - /, "").trim();
      continue;
    }
  }

  // Proton Pass doesn't expose modification time directly
  // Use current time as fallback
  return {
    id,
    name,
    username,
    password,
    url,
    notes,
    modifiedAt: new Date(),
    source: "proton",
  };
}

/**
 * Create a new item in Proton Pass
 */
export function createItem(vaultName: string, item: VaultItem): boolean {
  try {
    const args = [
      "pass-cli",
      "item",
      "create",
      "--vault-name",
      vaultName,
      "--title",
      item.name,
    ];
    if (item.username) {
      args.push("--field", `username=${item.username}`);
    }
    if (item.password) {
      args.push("--field", `password=${item.password}`);
    }
    if (item.url) {
      args.push("--url", item.url);
    }

    run(args);
    return true;
  } catch (error) {
    console.error(`Failed to create item in Proton Pass:`, error);
    return false;
  }
}

/**
 * Update an existing item in Proton Pass
 */
export function updateItem(
  vaultName: string,
  itemId: string,
  item: VaultItem,
): boolean {
  try {
    // pass-cli has no direct update command, delete and recreate
    run([
      "pass-cli",
      "item",
      "delete",
      "--vault-name",
      vaultName,
      "--item-id",
      itemId,
      "--force",
    ]);
    return createItem(vaultName, item);
  } catch (error) {
    console.error(`Failed to update item in Proton Pass:`, error);
    return false;
  }
}
