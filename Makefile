SHELL:=/bin/zsh

# Log helpers: a blank line and a bold "==>" header so each step stands out
# in the install log (same style Homebrew uses). Colours render in GitHub Actions too.
define log
@printf "\n\033[1;34m==> \033[1;37m%s\033[0m\n" "$(1)"
endef

define done
@printf "\033[1;32m==> Done\033[0m\n"
endef

all: sudo xdg_specs brew stow ohmyzsh stow-ohmyzsh-custom ohmyzsh-plugins duti mise gh-tools aws-credentials gpg-keys

sudo:
ifndef CI
	sudo -v
	while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
endif

xdg_specs:
	$(call log,Creating XDG Base Directory Specification)
	@mkdir -p "$(HOME)/.cache"
	@mkdir -p "$(HOME)/.config"
	@mkdir -p "$(HOME)/.local/share"
	@mkdir -p "$(HOME)/.local/state"
	@mkdir -p "$(XDG_CACHE_HOME)/zsh"
	@mkdir -p "$(XDG_CONFIG_HOME)/zsh"
	@mkdir -p "$(XDG_STATE_HOME)/zsh"
	@cp -f dot-files/dot-zshenv "$(HOME)/.zshenv"
	$(call done)

brew: brew-install brew-formulae brew-casks

brew-install:
# Skip if running in CI because Homebrew is already installed in macos-latest image
ifndef CI
	$(call log,Installing Homebrew)
	/bin/bash -c "$$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
	$(call done)
endif
ifdef CI
	$(call log,Updating Homebrew)
	@/opt/homebrew/bin/brew update
	$(call done)
endif

brew-formulae:
	$(call log,Installing Brew formulae)
	@/opt/homebrew/bin/brew bundle --file=homebrew/Brewfile
	$(call done)

brew-casks:
ifndef CI
	$(call log,Installing Brew casks)
	@/opt/homebrew/bin/brew bundle --file=homebrew/Caskfile
	$(call done)
endif

ohmyzsh:
	$(call log,Installing Oh My Zsh)
	@sh -c "$$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
	$(call done)

stow:
	$(call log,Installing dotfiles)
	@/opt/homebrew/bin/stow --target=$(HOME) --dotfiles --verbose=1 --no-folding --adopt --restow dot-files
	$(call done)

stow-ohmyzsh-custom:
	$(call log,Installing Oh My Zsh custom theme)
	@/opt/homebrew/bin/stow --target=$(XDG_CONFIG_HOME)/zsh/ohmyzsh/custom --verbose=1 --no-folding --adopt --restow ohmyzsh-custom
	$(call done)

ohmyzsh-plugins:
	$(call log,Installing zsh-autosuggestions and zsh-syntax-highlighting plugins)
	@git clone https://github.com/zsh-users/zsh-autosuggestions $(ZDOTDIR)/ohmyzsh/custom/plugins/zsh-autosuggestions
	@git clone https://github.com/zsh-users/zsh-syntax-highlighting.git $(ZDOTDIR)/ohmyzsh/custom/plugins/zsh-syntax-highlighting
	$(call done)

duti:
	$(call log,Setting default applications)
	@/opt/homebrew/bin/duti -v .duti
ifndef CI
	-@swift set-default-apps.swift .duti
endif
	$(call done)

mise:
	$(call log,Installing Node LTS / Python 3 / Ruby 4 / Rust stable / Claude Code with mise)
	@/opt/homebrew/bin/mise install
	@/opt/homebrew/bin/mise ls --current
	$(call done)

gh-tools:
	$(call log,Installing gh extensions and agent skills)
	@if /opt/homebrew/bin/gh auth status >/dev/null 2>&1; then \
		/opt/homebrew/bin/gh extension list | grep -q "github/gh-stack" || /opt/homebrew/bin/gh extension install github/gh-stack; \
		/opt/homebrew/bin/gh skill install github/gh-stack gh-stack --agent claude-code --scope user --force; \
	else \
		echo "gh is not signed in; run \`gh auth login\` and then \`make gh-tools\`"; \
	fi
	$(call done)

aws-credentials: aws-credentials-arqshoah aws-credentials-legado

aws-credentials-arqshoah:
	$(call log,Configuring AWS credentials for Arqshoah)
	@[[ -n $$aws_access_key_id ]] || read -rp "Enter AWS Access Key ID for Arqshoah: " aws_access_key_id; \
	/opt/homebrew/bin/aws configure set aws_access_key_id $$aws_access_key_id --profile arqshoah;

	@[[ -n $$aws_secret_access_key ]] || read -rp "Enter AWS Secret Access Key for Arqshoah: " aws_secret_access_key; \
	/opt/homebrew/bin/aws configure set aws_secret_access_key $$aws_secret_access_key --profile arqshoah
	$(call done)

aws-credentials-legado:
	$(call log,Configuring AWS credentials for Legado)
	@[[ -n $$aws_access_key_id ]] || read -rp "Enter AWS Access Key ID for Legado: " aws_access_key_id; \
	/opt/homebrew/bin/aws configure set aws_access_key_id $$aws_access_key_id --profile legado;

	@[[ -n $$aws_secret_access_key ]] || read -rp "Enter AWS Secret Access Key for Legado: " aws_secret_access_key; \
	/opt/homebrew/bin/aws configure set aws_secret_access_key $$aws_secret_access_key --profile legado;
	$(call done)

gpg-keys:
	$(call log,Setup GPG keys)
	@mkdir -p $(GNUPGHOME)
	@chown -R $$(whoami) $(GNUPGHOME)
	@find $(GNUPGHOME) -type f -exec chmod 600 {} \;
	@find $(GNUPGHOME) -type d -exec chmod 700 {} \;
ifndef CI
	@read -rp "Enter path to GPG key backup: " path_to_gpg_key; \
	/opt/homebrew/bin/gpg --import-options restore --import $$path_to_gpg_key
endif
	$(call done)

.PHONY: macos
macos:
	$(call log,Configuring macOS)
	@./macos.sh
	$(call done)

# Tests

test-all: test-stow test-mise-tools test-gh-tools test-aws-credentials test-gpg

test-stow:
	$(call log,Testing dotfiles)
	test -L "$(XDG_CONFIG_HOME)/aws/config"
	test -L "$(XDG_CONFIG_HOME)/git/config"
	test -L "$(XDG_CONFIG_HOME)/git/hooks/worktree-copy"
	test -L "$(XDG_CONFIG_HOME)/git/ignore"
	test -L "$(HOME)/.local/bin/thor-merge"
	test -L "$(XDG_CONFIG_HOME)/mise/config.toml"
	test -L "$(XDG_CONFIG_HOME)/mise/miserc.toml"
	test -L "$(XDG_CONFIG_HOME)/ngrok/ngrok.yml"
	test -L "$(XDG_CONFIG_HOME)/zsh/.zshrc"
	test -L "$(XDG_CONFIG_HOME)/zsh/.zlogin"
	test -L "$(HOME)/.zshenv"
	test -L "$(HOME)/.ssh/config"
	test -L "$(HOME)/.claude/CLAUDE.md"
	test -L "$(HOME)/.claude/settings.json"
	test -L "$(HOME)/.claude/rules/ruby-rails.md"
	test -L "$(HOME)/.claude/rules/vue-nuxt.md"
	test -L "$(HOME)/.claude/skills/dependency-updates/SKILL.md"
	test -L "$(XDG_CONFIG_HOME)/zsh/ohmyzsh/custom/themes/robbyrussell-custom.zsh-theme"
	$(call done)

test-mise-tools:
	$(call log,Testing mise tools)
	@/opt/homebrew/bin/mise install --dry-run-code
	@/opt/homebrew/bin/mise exec -- node --version
	@/opt/homebrew/bin/mise exec -- python --version
	@/opt/homebrew/bin/mise exec -- ruby --version
	@/opt/homebrew/bin/mise exec -- cargo --version
	@/opt/homebrew/bin/mise exec -- claude --version
	@gems=$$(/opt/homebrew/bin/mise config get tools.ruby.postinstall | sed "s/^gem install --no-document //"); \
	[[ -n $$gems ]] || { echo "no gem list found in tools.ruby.postinstall"; exit 1; }; \
	for gem in $${=gems}; do \
		/opt/homebrew/bin/mise exec -- gem list --installed --exact $$gem >/dev/null || { echo "missing gem: $$gem"; exit 1; }; \
	done
	$(call done)

test-gh-tools:
	$(call log,Testing gh extensions and agent skills)
	@/opt/homebrew/bin/gh extension list | grep -q "github/gh-stack"
	@test -f "$(HOME)/.claude/skills/gh-stack/SKILL.md"
	$(call done)

test-aws-credentials:
	$(call log,Testing AWS credentials)
	@[[ -s "$(XDG_DATA_HOME)/aws/credentials" ]]
	$(call done)

test-gpg:
	$(call log,Testing GPG keys)
	@[[ -d "$(XDG_DATA_HOME)/gnupg" && -O "$(XDG_DATA_HOME)/gnupg" && -r "$(XDG_DATA_HOME)/gnupg" && -w "$(XDG_DATA_HOME)/gnupg" && -x "$(XDG_DATA_HOME)/gnupg" ]]
	$(call done)
