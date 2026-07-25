/**
 * Common vault item structure
 */
export interface VaultItem {
  id: string;
  name: string;
  username?: string;
  password?: string;
  url?: string;
  notes?: string;
  modifiedAt: Date;
  source: "proton" | "1password";
}

/**
 * Sync action types
 */
export type SyncAction =
  | { type: "CREATE"; item: VaultItem; target: "proton" | "1password" }
  | {
      type: "UPDATE";
      item: VaultItem;
      target: "proton" | "1password";
      reason: string;
    }
  | { type: "SKIP"; item: VaultItem; reason: string };

/**
 * CLI options
 */
export interface CliOptions {
  dryRun: boolean;
  protonVault: string;
  onePasswordVault: string;
}

/**
 * Raw item from Proton Pass CLI
 */
export interface ProtonPassItem {
  id: string;
  title: string;
  username?: string;
  password?: string;
  urls?: string[];
  modifyTime?: string;
}

/**
 * Raw item from 1Password CLI
 */
export interface OnePasswordItem {
  id: string;
  title: string;
  fields?: Array<{ label: string; value: string }>;
  urls?: Array<{ href: string }>;
  updated_at?: string;
}
