{
  inputs,
  config,
  pkgs,
  lib,
  ...
}:
let
  slackWrapper = pkgs.writeShellScript "slack-mcp-wrapper" ''
    # Uses the sign-in it keeps in the Keychain. To sign in again, run the same command with --login
    exec ${pkgs.nodejs}/bin/node ${config.home.homeDirectory}/FQ/fq-skills/mcp-servers/slack-mcp/build/index.js
  '';

  atlassianWrapper = pkgs.writeShellScript "atlassian-mcp-wrapper" ''
    # Atlassian MCP wrapper - reads tokens from files and exports them

    ATLASSIAN_TOKEN=$(cat ${config.services.secretspec.secrets.ATLASSIAN_API_TOKEN.path} | tr -d '\n')

    export ATLASSIAN_API_TOKEN="$ATLASSIAN_TOKEN"
    export ATLASSIAN_SITE_NAME="floqast"
    export ATLASSIAN_USER_EMAIL="collin.diekvoss@floqast.com"

    exec ${pkgs.nodejs}/bin/npx -y @aashari/mcp-server-atlassian-jira
  '';

  grafanaWrapper = pkgs.writeShellScript "grafana-mcp-wrapper" ''
    GRAFANA_SERVICE_ACCOUNT_TOKEN=$(cat ${config.services.secretspec.secrets.GRAFANA_SERVICE_ACCOUNT_TOKEN.path} | tr -d '\n')

    export GRAFANA_URL="https://floqast.grafana.net"
    export GRAFANA_API_KEY="$GRAFANA_SERVICE_ACCOUNT_TOKEN"

    exec ${pkgs.nodejs}/bin/npx -y mcp-grafana-npx@latest
  '';

  pythonEnv = pkgs.python3.withPackages (
    ps: with ps; [
      boto3
      typer
    ]
  );
  fq-aws-cli = pkgs.writeShellScriptBin "fq-aws-cli" ''
    exec ${lib.getExe pythonEnv} $HOME/FQ/platform-monorepo/tools/fq-aws-cli/fq_aws/cli.py "$@"
  '';
  fq_auth = pkgs.writeShellScriptBin "fq_auth" ''
    exec ${lib.getExe fq-aws-cli} floqast_sso sso-sign-on "$@"
  '';

in
{
  imports = [
    ../../../modules/home/users/toyvo.nix
    inputs.mac-app-util.homeManagerModules.default
    inputs.catppuccin.homeModules.catppuccin
    inputs.nix-index-database.homeModules.nix-index
    inputs.nur.modules.homeManager.default
    inputs.nvf.homeModules.nvf
    ./secretspec-hm.nix
  ];
  nixpkgs = {
    overlays = [
      inputs.nixpkgs-esp-dev.overlays.default
      inputs.nur.overlays.default
      inputs.rust-overlay.overlays.default
      (_final: prev: {
        direnv = prev.direnv.overrideAttrs (_: {
          doCheck = false;
        });
      })
    ];
    config.allowUnfree = true;
  };
  home = {
    sessionVariables = {
      AWS_PROFILE = "fq1";
      AWS_REGION = "us-west-2";
      FQ_EMAIL = "collin.diekvoss@floqast.com";
      FQ_ENV = "fq1";
      NX_TUI = "false";
      RUN_ENV = "local";
      ZED_AWS_PROFILE = "fq14";
      ZED_AWS_REGION = "us-west-2";
    };
    packages = [
      fq-aws-cli
      fq_auth
    ];
  };
  programs = {
    bash.initExtra = ''
      if [ -e ${config.services.secretspec.templates."work-shell-secrets.env".path} ]; then
        set -a
        source ${config.services.secretspec.templates."work-shell-secrets.env".path}
        set +a
      fi
    '';
    zsh.initContent = ''
      if [ -e ${config.services.secretspec.templates."work-shell-secrets.env".path} ]; then
        set -a
        source ${config.services.secretspec.templates."work-shell-secrets.env".path}
        set +a
      fi
    '';
    fish.interactiveShellInit = ''
      if test -e ${config.services.secretspec.templates."work-shell-secrets.env".path}
        sourceenv ${config.services.secretspec.templates."work-shell-secrets.env".path} > /dev/null 2>&1
      end
    '';
    ssh.settings."github-emu" = {
      HostName = "github.com";
      IdentitiesOnly = "yes";
      IdentityFile = [
        "${config.home.homeDirectory}/.local/state/secretspec-keys/GITHUB_WORK_AUTH_RSA4096"
        "${config.home.homeDirectory}/.local/state/secretspec-keys/GITHUB_WORK_AUTH_MLDSA44_ED25519"
      ];
    };
    git = {
      settings.url = {
        "git@github-emu:FloQastInc".insteadOf = [
          "git@github.com:floqastinc"
          "git@github.com:floqastInc"
          "git@github.com:FloQastInc"
          "ssh://git@github.com/floqastinc"
          "ssh://git@github.com/floqastInc"
          "ssh://git@github.com/FloQastInc"
          "git+ssh://git@github.com/floqastinc"
          "git+ssh://git@github.com/floqastInc"
          "git+ssh://git@github.com/FloQastInc"
        ];
        "git@github-emu:CollinDie_floqast".insteadOf = [
          "git@github.com:CollinDie_floqast"
          "ssh://git@github.com/CollinDie_floqast"
          "git+ssh://git@github.com/CollinDie_floqast"
        ];
      };
      includes = [
        {
          condition = "gitdir:~/FQ/**";
          contents.user.email = "Collin.Diekvoss@FloQast.com";
          # TODO: when github/forgejo/tangled all support pq signing/auth keys
          # contents.user.signingKey = config.services.secretspec.secrets.GIT_WORK_SIGN_MLDSA44_ED25519.path;
          # Private key path (not _PUB): git ssh signing derives the
          # public key itself; _PUB sibling convention does not exist
          # in the secretspec runtime layout.
          contents.user.signingKey = "${config.home.homeDirectory}/.local/state/secretspec-keys/git_work_sign_rsa4096.pub";
        }
      ];
    };
    volta.enable = true;
    infinity = {
      enable = true;
      defaultModel = "opencode-go/muse-ember-1.1";
      toolSets = [
        {
          type = "mcp_server";
          name = "atlassian";
          command = [ "${atlassianWrapper}" ];
        }
        {
          type = "mcp_server";
          name = "grafana";
          command = [ "${grafanaWrapper}" ];
        }
        {
          type = "mcp_server";
          name = "slack";
          command = [ "${slackWrapper}" ];
        }
      ];
    };
    pi-coding-agent = {
      enable = true;
      settings = {
        defaultModel = lib.mkForce "muse-ember-1.1";
        defaultProvider = lib.mkForce "opencode-go";
      };
      auth.amazon-bedrock = {
        type = "api_key";
        env = {
          AWS_REGION = "us-west-2";
          AWS_PROFILE = "fq14";
        };
      };
      mcpServers = {
        github-work = {
          url = "https://api.githubcopilot.com/mcp";
          headers.Authorization = "!echo Bearer $(cat ${config.services.secretspec.secrets.GITHUB_WORK_PAT.path})";
        };
        atlassian.command = "${atlassianWrapper}";
        grafana.command = "${grafanaWrapper}";
        slack.command = "${slackWrapper}";
      };
    };
    opencode.settings = {
      provider.amazon-bedrock.options = {
        region = "us-west-2";
        profile = "fq14";
      };
      permission.external_directory = {
        "${config.home.homeDirectory}/.fq/**" = "allow";
        "${config.home.homeDirectory}/FQ/**" = "allow";
      };
      agent = {
        cavecrew-investigator.model = "opencode/deepseek-v4-flash-free";
        cavecrew-reviewer.model = "opencode/deepseek-v4-flash-free";
      };
      mcp = {
        github-work = {
          type = "remote";
          enabled = true;
          url = "https://api.githubcopilot.com/mcp";
          headers.Authorization = "Bearer {file:${config.services.secretspec.secrets.GITHUB_WORK_PAT.path}}";
        };
        atlassian = {
          type = "local";
          enabled = true;
          command = [ atlassianWrapper ];
        };
        slack = {
          type = "local";
          enabled = true;
          command = [ slackWrapper ];
        };
        grafana = {
          type = "local";
          enabled = true;
          command = [ grafanaWrapper ];
        };
      };
    };
  };
}
