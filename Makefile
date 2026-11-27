# Farplay: the everyday commands. `make` lists them.
#
# The real build is CMake with Ninja in ./build; this only wraps it, so the
# two never disagree. Set NO_COLOR=1 for plain output.

BUILD  ?= build
BIN    := $(BUILD)/gui/farplay
LOGS   := $(HOME)/.local/share/Farplay/Farplay/log
CMAKE_FLAGS ?= -G Ninja -DCMAKE_BUILD_TYPE=Release \
	-DCHIAKI_ENABLE_TESTS=OFF -DCHIAKI_ENABLE_CLI=OFF -DCHIAKI_USE_SYSTEM_CURL=ON \
	-DCHIAKI_ENABLE_STEAMDECK_NATIVE=OFF -DCHIAKI_ENABLE_STEAM_SHORTCUT=OFF

ifeq ($(NO_COLOR),)
  B := \033[1m
  D := \033[2m
  R := \033[0m
  BLUE := \033[38;5;39m
  PINK := \033[38;5;205m
  GREEN := \033[38;5;78m
  AMBER := \033[38;5;215m
  RED := \033[38;5;203m
endif

# The four buttons, in their colours.
MARK := $(GREEN)△$(R) $(RED)○$(R) $(BLUE)✕$(R) $(PINK)□$(R)
step = printf '\n$(BLUE)▸$(R) $(B)%s$(R)\n' $(1)
done = printf '$(GREEN)✔$(R) %s\n' $(1)

.DEFAULT_GOAL := help
.PHONY: help build configure rebuild run clean status update logs stalls

help: ## This list
	@printf '\n  $(MARK)  $(B)Farplay$(R) $(D)%s$(R)\n\n' "$$(git describe --tags --always --dirty 2>/dev/null)"
	@awk 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  $(BLUE)make %-10s$(R) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@printf '\n  $(D)The binary is %s; make status says what the launcher runs.$(R)\n\n' "$(BIN)"

$(BUILD)/build.ninja:
	@$(call step,"Configuring")
	@git submodule --quiet update --init third-party/nanopb third-party/jerasure third-party/gf-complete
	@cmake -S . -B $(BUILD) $(CMAKE_FLAGS) | grep -E 'Warning|Error|Configuring done' || true

configure: ## Run CMake again with the standard options
	@rm -f $(BUILD)/build.ninja
	@$(MAKE) --no-print-directory $(BUILD)/build.ninja

build: $(BUILD)/build.ninja ## Build what changed
	@$(call step,"Building")
	@start=$$(date +%s); \
	cmake --build $(BUILD) || { printf '$(RED)✘$(R) $(B)The build failed$(R)\n'; exit 1; }; \
	took=$$(( $$(date +%s) - start )); \
	printf '$(GREEN)✔$(R) $(B)%s$(R)  $(D)%s · %ss · %s$(R)\n' "$(BIN)" \
		"$$(du -h $(BIN) | cut -f1)" "$$took" "$$(git describe --tags --always --dirty 2>/dev/null)"

rebuild: ## Throw the build away and build everything
	@$(MAKE) --no-print-directory clean
	@$(MAKE) --no-print-directory build

run: build ## Build, then start Farplay
	@$(call step,"Starting Farplay")
	@$(BIN)

clean: ## Remove the build folder
	@rm -rf build
	@$(call done,"Removed build")

status: ## Where the checkout and the build stand
	@printf '\n  $(MARK)  $(B)Farplay$(R)\n\n'
	@printf '  $(D)version$(R)   %s\n' "$$(git describe --tags --always --dirty)"
	@printf '  $(D)branch$(R)    %s  $(D)%s ahead, %s behind origin$(R)\n' "$$(git branch --show-current)" \
		"$$(git rev-list --count @{u}..HEAD 2>/dev/null || echo '?')" "$$(git rev-list --count HEAD..@{u} 2>/dev/null || echo '?')"
	@printf '  $(D)changes$(R)   %s files\n' "$$(git status --porcelain | wc -l)"
	@if [ -x $(BIN) ]; then \
		if [ -n "$$(find gui lib CMakeLists.txt -newer $(BIN) -type f -print -quit)" ]; then \
			printf '  $(D)build$(R)     $(AMBER)older than the source: make build$(R)\n'; \
		else printf '  $(D)build$(R)     $(GREEN)up to date$(R)  $(D)%s$(R)\n' "$$(date -r $(BIN) '+%d %b %H:%M')"; fi; \
	else printf '  $(D)build$(R)     $(AMBER)none yet: make build$(R)\n'; fi
	@printf '  $(D)launcher$(R)  %s\n\n' "$$(readlink -f "$$(command -v farplay 2>/dev/null)" 2>/dev/null || echo 'no farplay command on the PATH')"

update: ## Pull the latest main, then build
	@$(call step,"Pulling")
	@git pull --ff-only
	@$(MAKE) --no-print-directory build

logs: ## The latest session log
	@f=$$(ls -t $(LOGS)/chiaki_session_* 2>/dev/null | head -1); \
	if [ -n "$$f" ]; then printf '$(D)%s$(R)\n' "$$f"; tail -n 40 "$$f"; else echo "No session logs in $(LOGS)"; fi

stalls: ## Moments the interface stopped answering
	@grep -E '^####|^== ' $(LOGS)/gui-stalls.log 2>/dev/null | tail -n 20 || echo "No stalls recorded"
