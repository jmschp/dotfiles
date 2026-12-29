SHELL:=/bin/zsh

# Log helpers: a blank line and a bold "==>" header so each step stands out
# in the install log (same style Homebrew uses). Colours render in GitHub Actions too.
define log
@printf "\n\033[1;34m==> \033[1;37m%s\033[0m\n" "$(1)"
endef

define done
@printf "\033[1;32m==> Done\033[0m\n"
endef

all: sudo xdg_specs brew claude-profiles stow ohmyzsh stow-ohmyzsh-custom ohmyzsh-plugins duti claude-desktop-launchers mise gh-tools aws-credentials gpg-keys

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

# Skipped when already installed: the installer exits 1 if its folder exists, and git clone
# fails on a non-empty folder, so a second `make` would stop here.
ohmyzsh:
	$(call log,Installing Oh My Zsh)
	@[[ -d "$(ZDOTDIR)/ohmyzsh" ]] || sh -c "$$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
	$(call done)

# Claude Code profiles (see CLAUDE.md): personal in ~/.config/claude-personal, reached as ~/.claude
# so it is the default everywhere, and LegalNature in ~/.config/claude-ln, chosen with
# CLAUDE_CONFIG_DIR (claude-ln, Claude Work). An existing ~/.claude is never moved automatically.
claude-profiles:
	$(call log,Creating Claude Code profile folders)
	@if [[ -d "$(HOME)/.claude" && ! -L "$(HOME)/.claude" ]]; then \
		if [[ -e "$(XDG_CONFIG_HOME)/claude-personal" ]]; then \
			echo "~/.claude is a folder and $(XDG_CONFIG_HOME)/claude-personal already exists, so moving one into the other would nest it."; \
			echo "Check $(XDG_CONFIG_HOME)/claude-personal, remove it if it holds only stowed links, then run make claude-profiles again."; \
			exit 1; \
		fi; \
		echo "~/.claude is a folder. Quit every Claude session, then make it the personal profile once with:"; \
		echo "  find ~/.claude -maxdepth 3 -type l -lname '*dot-files/dot-claude/*' -delete"; \
		echo "  mv ~/.claude $(XDG_CONFIG_HOME)/claude-personal && ln -s $(XDG_CONFIG_HOME)/claude-personal ~/.claude"; \
		echo "  make stow"; \
		exit 1; \
	fi
	@mkdir -p "$(XDG_CONFIG_HOME)/claude-ln" "$(XDG_CONFIG_HOME)/claude-personal"
	@if [[ -L "$(HOME)/.claude" && ! "$(HOME)/.claude" -ef "$(XDG_CONFIG_HOME)/claude-personal" ]]; then \
		echo "~/.claude links to $$(readlink "$(HOME)/.claude"), not the personal profile."; \
		if [[ "$(HOME)/.claude" -ef "$(XDG_CONFIG_HOME)/claude-ln" ]]; then \
			echo "That is the LegalNature profile (the old default). Quit every Claude session, then swap once with:"; \
			echo "  mv ~/.claude.json $(XDG_CONFIG_HOME)/claude-ln/.claude.json"; \
			echo "  [[ -f $(XDG_CONFIG_HOME)/claude-personal/.claude.json ]] && mv $(XDG_CONFIG_HOME)/claude-personal/.claude.json ~/.claude.json"; \
			echo "  sed -i '' 's#$(HOME)/.claude/#$(XDG_CONFIG_HOME)/claude-ln/#g' $(XDG_CONFIG_HOME)/claude-ln/plugins/*.json"; \
			echo "  rm ~/.claude && ln -s $(XDG_CONFIG_HOME)/claude-personal ~/.claude"; \
			echo "then sign both profiles in again: claude /login (personal) and claude-ln /login (LegalNature)."; \
			echo "Finish background jobs first: claude-ln/daemon and claude-ln/jobs keep ~/.claude paths, which then lead to personal."; \
		else \
			echo "Point it at the personal profile: rm ~/.claude && ln -s $(XDG_CONFIG_HOME)/claude-personal ~/.claude"; \
		fi; \
		exit 1; \
	fi
	@[[ -L "$(HOME)/.claude" ]] || ln -s "$(XDG_CONFIG_HOME)/claude-personal" "$(HOME)/.claude"
	$(call done)

# Depends on claude-profiles so Stow never creates the profile folders while ~/.claude is still a folder.
stow: claude-profiles
	$(call log,Installing dotfiles)
	@/opt/homebrew/bin/stow --target=$(HOME) --dotfiles --verbose=1 --no-folding --adopt --restow dot-files
	@/opt/homebrew/bin/stow --target=$(XDG_CONFIG_HOME)/claude-ln --verbose=1 --no-folding --adopt --restow claude
	@/opt/homebrew/bin/stow --target=$(XDG_CONFIG_HOME)/claude-personal --verbose=1 --no-folding --adopt --restow claude
	$(call done)

stow-ohmyzsh-custom:
	$(call log,Installing Oh My Zsh custom theme)
	@/opt/homebrew/bin/stow --target=$(XDG_CONFIG_HOME)/zsh/ohmyzsh/custom --verbose=1 --no-folding --adopt --restow ohmyzsh-custom
	$(call done)

ohmyzsh-plugins:
	$(call log,Installing zsh-autosuggestions and zsh-syntax-highlighting plugins)
	@[[ -d "$(ZDOTDIR)/ohmyzsh/custom/plugins/zsh-autosuggestions" ]] || git clone https://github.com/zsh-users/zsh-autosuggestions "$(ZDOTDIR)/ohmyzsh/custom/plugins/zsh-autosuggestions"
	@[[ -d "$(ZDOTDIR)/ohmyzsh/custom/plugins/zsh-syntax-highlighting" ]] || git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$(ZDOTDIR)/ohmyzsh/custom/plugins/zsh-syntax-highlighting"
	$(call done)

duti:
	$(call log,Setting default applications)
	@/opt/homebrew/bin/duti -v .duti
	$(call done)

# Two Claude desktop launchers. Claude Personal opens the normal copy (default data folder and
# the default ~/.claude profile). Claude Work opens a second copy with its own data folder and
# CLAUDE_CONFIG_DIR set to the LegalNature profile (the app reads it from its own environment
# for its Code tab), so each stays signed in to its own account. Both use `open -n`: a plain
# `open -a Claude` (the Dock icon) brings forward whichever copy is already running.
claude-desktop-launchers:
ifndef CI
	$(call log,Building Claude desktop launchers)
	@mkdir -p "$(HOME)/Applications"
	@rm -rf "$(HOME)/Applications/Claude Personal.app" "$(HOME)/Applications/Claude Work.app"
	@/usr/bin/osacompile -o "$(HOME)/Applications/Claude Personal.app" -e 'do shell script "open -n -a /Applications/Claude.app"'
	@/usr/bin/osacompile -o "$(HOME)/Applications/Claude Work.app" -e 'do shell script "open -n -a /Applications/Claude.app --env CLAUDE_CONFIG_DIR=$(XDG_CONFIG_HOME)/claude-ln --args --user-data-dir=" & quoted form of (POSIX path of (path to home folder) & "Library/Application Support/Claude-work")'
	@for app in "Claude Personal" "Claude Work"; do \
		cp -f /Applications/Claude.app/Contents/Resources/electron.icns "$(HOME)/Applications/$$app.app/Contents/Resources/applet.icns"; \
		rm -f "$(HOME)/Applications/$$app.app/Contents/Resources/Assets.car"; \
		/usr/bin/codesign --force --sign - "$(HOME)/Applications/$$app.app" 2>/dev/null; \
		touch "$(HOME)/Applications/$$app.app"; \
	done
	$(call done)
endif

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
		/opt/homebrew/bin/gh skill install github/gh-stack gh-stack --dir "$(XDG_CONFIG_HOME)/claude-ln/skills" --force; \
	else \
		echo "gh is not signed in; run \`gh auth login\` and then \`make gh-tools\`"; \
	fi
	$(call done)

aws-credentials: aws-credentials-arqshoah aws-credentials-legado

# Prompts use zsh's `read "name?prompt"`: in zsh, `read -p` reads from a coprocess, not a prompt.
# The secret is read with -s so it is not echoed.
aws-credentials-arqshoah:
	$(call log,Configuring AWS credentials for Arqshoah)
	@[[ -n $$aws_access_key_id ]] || read -r "aws_access_key_id?Enter AWS Access Key ID for Arqshoah: "; \
	/opt/homebrew/bin/aws configure set aws_access_key_id "$$aws_access_key_id" --profile arqshoah

	@[[ -n $$aws_secret_access_key ]] || { read -rs "aws_secret_access_key?Enter AWS Secret Access Key for Arqshoah: "; echo; }; \
	/opt/homebrew/bin/aws configure set aws_secret_access_key "$$aws_secret_access_key" --profile arqshoah
	$(call done)

aws-credentials-legado:
	$(call log,Configuring AWS credentials for Legado)
	@[[ -n $$aws_access_key_id ]] || read -r "aws_access_key_id?Enter AWS Access Key ID for Legado: "; \
	/opt/homebrew/bin/aws configure set aws_access_key_id "$$aws_access_key_id" --profile legado

	@[[ -n $$aws_secret_access_key ]] || { read -rs "aws_secret_access_key?Enter AWS Secret Access Key for Legado: "; echo; }; \
	/opt/homebrew/bin/aws configure set aws_secret_access_key "$$aws_secret_access_key" --profile legado
	$(call done)

# ${~path_to_gpg_key} expands a ~ typed at the prompt (a quoted read leaves it literal).
gpg-keys:
	$(call log,Setup GPG keys)
	@mkdir -p $(GNUPGHOME)
	@chown -R $$(whoami) $(GNUPGHOME)
	@find $(GNUPGHOME) -type f -exec chmod 600 {} \;
	@find $(GNUPGHOME) -type d -exec chmod 700 {} \;
ifndef CI
	@read -r "path_to_gpg_key?Enter path to GPG key backup: "; \
	/opt/homebrew/bin/gpg --import-options restore --import $${~path_to_gpg_key}
endif
	$(call done)

.PHONY: macos
macos:
	$(call log,Configuring macOS)
	@./macos.sh
	$(call done)

# Tests

test-all: test-stow test-mise-tools test-gh-tools test-aws-credentials test-gpg test-claude-launchers

test-stow:
	$(call log,Testing dotfiles)
	test -L "$(XDG_CONFIG_HOME)/aws/config"
	test -L "$(XDG_CONFIG_HOME)/git/config"
	test -L "$(XDG_CONFIG_HOME)/git/hooks/worktree-copy"
	test -L "$(XDG_CONFIG_HOME)/git/ignore"
	test -L "$(XDG_CONFIG_HOME)/irb/irbrc"
	test -L "$(HOME)/.local/bin/thor-merge"
	test -L "$(XDG_CONFIG_HOME)/mise/config.toml"
	test -L "$(XDG_CONFIG_HOME)/mise/miserc.toml"
	test -L "$(XDG_CONFIG_HOME)/ngrok/ngrok.yml"
	test -L "$(XDG_CONFIG_HOME)/npm/npmrc"
	test -L "$(XDG_CONFIG_HOME)/zsh/.zshrc"
	test -L "$(XDG_CONFIG_HOME)/zsh/.zlogin"
	test -L "$(HOME)/.zshenv"
	test -L "$(HOME)/.ssh/config"
	test "$(HOME)/.claude" -ef "$(XDG_CONFIG_HOME)/claude-personal"
	@for profile in claude-ln claude-personal; do \
		for f in CLAUDE.md settings.json rules/ruby-rails.md rules/vue-nuxt.md skills/dependency-updates/SKILL.md; do \
			test -L "$(XDG_CONFIG_HOME)/$$profile/$$f" || { echo "missing link: $$profile/$$f"; exit 1; }; \
		done; \
	done
	test -L "$(XDG_CONFIG_HOME)/claude-ln/rules/legalnature.md"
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
	@test -f "$(XDG_CONFIG_HOME)/claude-ln/skills/gh-stack/SKILL.md"
	@test -f "$(XDG_CONFIG_HOME)/claude-personal/skills/gh-stack/SKILL.md"
	$(call done)

test-claude-launchers:
ifndef CI
	$(call log,Testing Claude desktop launchers)
	@/usr/bin/codesign --verify "$(HOME)/Applications/Claude Personal.app" "$(HOME)/Applications/Claude Work.app"
	@/usr/bin/osadecompile "$(HOME)/Applications/Claude Work.app/Contents/Resources/Scripts/main.scpt" | grep -q "CLAUDE_CONFIG_DIR=$(XDG_CONFIG_HOME)/claude-ln --args --user-data-dir="
	$(call done)
endif

test-aws-credentials:
	$(call log,Testing AWS credentials)
	@[[ -s "$(XDG_DATA_HOME)/aws/credentials" ]]
	$(call done)

test-gpg:
	$(call log,Testing GPG keys)
	@[[ -d "$(XDG_DATA_HOME)/gnupg" && -O "$(XDG_DATA_HOME)/gnupg" && -r "$(XDG_DATA_HOME)/gnupg" && -w "$(XDG_DATA_HOME)/gnupg" && -x "$(XDG_DATA_HOME)/gnupg" ]]
	$(call done)
