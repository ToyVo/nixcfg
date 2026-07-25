# Home Manager SecretSpec for the work machine (mirrors
# MacBook-Pro/MacMini-M1): dedicated manifest (work-secretspec.toml)
# carrying the work keys plus the toyvo keys the shared profile
# consumes; the shared toyvo profile switches its keys to these
# secretspec paths automatically when this is enabled.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  imports = [ inputs.secretspec.homeModules.default ];

  services.secretspec = {
    enable = true;
    manifest = pkgs.writeText "fq-work-secretspec.toml" (builtins.readFile ./work-secretspec.toml);
    profile = "default";
    buildFeatures = [ "cli" ];
    extraPackages = [ pkgs.proton-pass-cli ];
    templates = {
      "work-shell-secrets.env".content = ''
        LILJWTY_GATE=${config.services.secretspec.secrets.WORK_HTTP_HEADER_GATE.placeholder}
        X_LILJWTY_GATE=${config.services.secretspec.secrets.WORK_HTTP_HEADER_GATE.placeholder}
        ATLASSIAN_API_TOKEN=${config.services.secretspec.secrets.ATLASSIAN_API_TOKEN.placeholder}
        JIRA_API_TOKEN=${config.services.secretspec.secrets.ATLASSIAN_API_TOKEN.placeholder}
        GITHUB_TOKEN=${config.services.secretspec.secrets.GITHUB_WORK_PAT.placeholder}
      '';
    };
  };

  # Lazy PAT re-login: imperative per-user PAT at
  # ~/.local/state/protonpass/proton-pass-pat (0600). Runs before the
  # upstream `secretspec` activation entry.
  home.activation.secretspec-protonpass-login = lib.hm.dag.entryBefore [ "secretspec" ] ''
    pass_cli=${pkgs.proton-pass-cli}/bin/pass-cli
    # pass-cli refuses a session dir accessible by group/others (activation
    # umask creates it 0755), so normalize before any check.
    run mkdir -p "$HOME/.local/share/proton-pass-cli/.session"
    run chmod 700 "$HOME/.local/share/proton-pass-cli/.session"
    if ! run $pass_cli info >/dev/null 2>&1; then
      echo "secretspec HM: pass-cli session missing/expired, re-logging in with PAT" >&2
      pat_file="$HOME/.local/state/protonpass/proton-pass-pat"
      if [ -f "$pat_file" ]; then
        IFS= read -r PROTON_PASS_PERSONAL_ACCESS_TOKEN < "$pat_file"
        export PROTON_PASS_PERSONAL_ACCESS_TOKEN
        run $pass_cli logout --force >/dev/null 2>&1 || true
        run $pass_cli login || echo "secretspec HM: WARNING pass-cli login failed; refresh may fail" >&2
      else
        echo "secretspec HM: WARNING $pat_file missing; refresh will fail" >&2
      fi
    fi
  '';

  # Normalized farm copies of the work private keys: vault round-trips
  # strip the final newline, which OpenSSH rejects as "invalid format"
  # (same failure the toyvo farm in the shared profile normalizes).
  # Signing pair uses lowercase dot-convention names for git/jj.
  home.activation.secretspec-work-keys = lib.hm.dag.entryAfter [ "secretspec" ] ''
    work_keys_dir="$HOME/.local/state/secretspec-keys"
    run mkdir -p $work_keys_dir
    run rm -f $work_keys_dir/git_work_sign_rsa4096 $work_keys_dir/git_work_sign_rsa4096.pub $work_keys_dir/GITHUB_WORK_AUTH_RSA4096 $work_keys_dir/GITHUB_WORK_AUTH_MLDSA44_ED25519
    run ${lib.getExe pkgs.gawk} '{sub(/\r$/,""); sub(/[[:space:]]+$/,"")} NR==1{sub(/^[[:space:]]+/,"")} !found && $0==""{next} {found=1; print}' ${config.services.secretspec.secrets.GIT_WORK_SIGN_RSA4096.path} > $work_keys_dir/git_work_sign_rsa4096
    run ${lib.getExe pkgs.gawk} '{sub(/\r$/,""); sub(/[[:space:]]+$/,"")} NR==1{sub(/^[[:space:]]+/,"")} !found && $0==""{next} {found=1; print}' ${config.services.secretspec.secrets.GIT_WORK_SIGN_RSA4096_PUB.path} > $work_keys_dir/git_work_sign_rsa4096.pub
    run ${lib.getExe pkgs.gawk} '{sub(/\r$/,""); sub(/[[:space:]]+$/,"")} NR==1{sub(/^[[:space:]]+/,"")} !found && $0==""{next} {found=1; print}' ${config.services.secretspec.secrets.GITHUB_WORK_AUTH_RSA4096.path} > $work_keys_dir/GITHUB_WORK_AUTH_RSA4096
    run ${lib.getExe pkgs.gawk} '{sub(/\r$/,""); sub(/[[:space:]]+$/,"")} NR==1{sub(/^[[:space:]]+/,"")} !found && $0==""{next} {found=1; print}' ${config.services.secretspec.secrets.GITHUB_WORK_AUTH_MLDSA44_ED25519.path} > $work_keys_dir/GITHUB_WORK_AUTH_MLDSA44_ED25519
    run chmod 0400 $work_keys_dir/git_work_sign_rsa4096 $work_keys_dir/GITHUB_WORK_AUTH_RSA4096 $work_keys_dir/GITHUB_WORK_AUTH_MLDSA44_ED25519
    run chmod 0644 $work_keys_dir/git_work_sign_rsa4096.pub
  '';
}
