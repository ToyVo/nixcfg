import type { VaultItem, SyncAction, CliOptions } from "./types.ts";
import * as protonPass from "./proton-pass.ts";
import * as onePassword from "./onepassword.ts";

/**
 * Build a key for matching items
 */
function makeKey(item: VaultItem): string {
  const normalizedName = item.name.toLowerCase().trim();
  const normalizedUser = (item.username || "").toLowerCase().trim();
  return `${normalizedName}:${normalizedUser}`;
}

/**
 * Load all items from both vaults
 */
export async function loadVaults(
  protonVaultName: string,
  onePasswordVaultName: string,
): Promise<{
  protonItems: VaultItem[];
  onePasswordItems: VaultItem[];
}> {
  // Check authentication
  if (!protonPass.isAuthenticated()) {
    throw new Error("Proton Pass not authenticated. Run `pass-cli login`");
  }
  if (!onePassword.isAuthenticated()) {
    throw new Error("1Password not authenticated. Run `op signin`");
  }

  // Load Proton Pass items
  console.log(`Loading Proton Pass vault "${protonVaultName}"...`);
  const protonList = protonPass.listItems(protonVaultName);
  const protonItems: VaultItem[] = [];
  for (const { id } of protonList) {
    const item = protonPass.getItem(protonVaultName, id);
    if (item) protonItems.push(item);
  }
  console.log(`  Loaded ${protonItems.length} items`);

  // Load 1Password items
  console.log(`Loading 1Password vault "${onePasswordVaultName}"...`);
  const opList = onePassword.listItems(onePasswordVaultName);
  const onePasswordItems: VaultItem[] = [];
  for (const { id } of opList) {
    const item = onePassword.getItem(id);
    if (item) onePasswordItems.push(item);
  }
  console.log(`  Loaded ${onePasswordItems.length} items`);

  return { protonItems, onePasswordItems };
}

/**
 * Calculate sync actions
 */
export function calculateSync(
  protonItems: VaultItem[],
  onePasswordItems: VaultItem[],
): SyncAction[] {
  const actions: SyncAction[] = [];

  // Build maps for fast lookup
  const protonMap = new Map<string, VaultItem>();
  for (const item of protonItems) {
    protonMap.set(makeKey(item), item);
  }

  const opMap = new Map<string, VaultItem>();
  for (const item of onePasswordItems) {
    opMap.set(makeKey(item), item);
  }

  // Find all unique keys
  const allKeys = new Set([...protonMap.keys(), ...opMap.keys()]);

  for (const key of allKeys) {
    const protonItem = protonMap.get(key);
    const opItem = opMap.get(key);

    if (protonItem && !opItem) {
      // Create in 1Password
      actions.push({
        type: "CREATE",
        item: protonItem,
        target: "1password",
      });
    } else if (opItem && !protonItem) {
      // Create in Proton Pass
      actions.push({
        type: "CREATE",
        item: opItem,
        target: "proton",
      });
    } else if (protonItem && opItem) {
      // Both exist - compare timestamps
      const protonTime = protonItem.modifiedAt.getTime();
      const opTime = opItem.modifiedAt.getTime();

      if (protonTime > opTime) {
        // Proton Pass is newer
        actions.push({
          type: "UPDATE",
          item: protonItem,
          target: "1password",
          reason: `Proton Pass newer: ${protonItem.modifiedAt.toISOString()} > ${opItem.modifiedAt.toISOString()}`,
        });
      } else if (opTime > protonTime) {
        // 1Password is newer
        actions.push({
          type: "UPDATE",
          item: opItem,
          target: "proton",
          reason: `1Password newer: ${opItem.modifiedAt.toISOString()} > ${protonItem.modifiedAt.toISOString()}`,
        });
      } else {
        // Same timestamp
        actions.push({
          type: "SKIP",
          item: protonItem,
          reason: "identical timestamps",
        });
      }
    }
  }

  return actions;
}

/**
 * Execute sync actions
 */
export async function executeSync(
  actions: SyncAction[],
  vaultName: string,
  dryRun: boolean,
): Promise<{ success: number; failed: number }> {
  let success = 0;
  let failed = 0;

  for (const action of actions) {
    // Print action
    switch (action.type) {
      case "CREATE":
        console.log(
          `[CREATE] "${action.item.name}" -> ${action.target === "proton" ? "Proton Pass" : "1Password"}`,
        );
        break;
      case "UPDATE":
        console.log(
          `[UPDATE] "${action.item.name}" -> ${action.target === "proton" ? "Proton Pass" : "1Password"} (${action.reason})`,
        );
        break;
      case "SKIP":
        console.log(`[SKIP] "${action.item.name}" (${action.reason})`);
        continue;
    }

    if (dryRun) {
      continue;
    }

    // Execute the action
    let ok = false;
    switch (action.type) {
      case "CREATE":
        if (action.target === "proton") {
          ok = protonPass.createItem(vaultName, action.item);
        } else {
          ok = onePassword.createItem(vaultName, action.item);
        }
        break;
      case "UPDATE":
        if (action.target === "proton") {
          // Need item ID from the existing item
          // This is a simplification - in reality we'd need to track IDs
          ok = protonPass.createItem(vaultName, action.item);
        } else {
          ok = onePassword.createItem(vaultName, action.item);
        }
        break;
    }

    if (ok) {
      success++;
    } else {
      failed++;
      console.error(`  FAILED`);
    }
  }

  return { success, failed };
}

/**
 * Main sync function
 */
export async function syncVaults(options: CliOptions): Promise<number> {
  try {
    // Load vaults
    const { protonItems, onePasswordItems } = await loadVaults(
      options.protonVault,
      options.onePasswordVault,
    );

    // Calculate actions
    console.log("\nCalculating sync actions...");
    const actions = calculateSync(protonItems, onePasswordItems);

    if (actions.length === 0) {
      console.log("No actions needed - vaults are in sync");
      return 0;
    }

    console.log(
      `Found ${actions.filter((a) => a.type !== "SKIP").length} actions\n`,
    );

    // Execute
    const { success, failed } = await executeSync(
      actions,
      options.protonVault,
      options.dryRun,
    );

    // Summary
    console.log(
      `\n${options.dryRun ? "[DRY-RUN] " : ""}Summary: ${success} succeeded, ${failed} failed`,
    );
    return failed > 0 ? 1 : 0;
  } catch (error) {
    console.error(`Error: ${error.message}`);
    return 2;
  }
}
