# Utility commands for the app repo. `make` lists them.
#
# Variables: PYTHON (default python3), CATALOG_URL (default: the published catalog),
#            DERIVED_DATA (for `make strings`; default Xcode's DerivedData).

PYTHON       ?= python3
CATALOG_URL  ?=
DERIVED_DATA ?=

.DEFAULT_GOAL := help
.PHONY: help catalog catalog-check project check-project strings icons test test-swift \
        build android check website website-shelf

help: ## List the commands
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z_-]+:.*## / {printf "  \033[1m%-14s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

# --- Catalog (bundled copy of norse-catalog) ---------------------------------

catalog: ## Pull the published catalog, verifying its signature, into the three bundled copies (CATALOG_URL=...; needs OpenSSL 3)
	scripts/sync-catalog.sh $(CATALOG_URL)

catalog-check: ## Check the three bundled copies agree and match their manifest (offline, no writes)
	$(PYTHON) scripts/check-catalog.py

# --- Website (website/, published to norsemixology.app) ----------------------

website: ## Serve the website on localhost:8000
	$(PYTHON) -m http.server 8000 --directory website

website-shelf: ## Rebuild the front page's bottles and drinks from the bundled catalog (after `make catalog`)
	$(PYTHON) scripts/build-website-shelf.py

# --- iOS project -------------------------------------------------------------

project: ## Regenerate ios/NorseMixology.xcodeproj from ios/project.yml (needs xcodegen)
	cd ios && xcodegen generate

check-project: project ## Fail if the committed Xcode project differs from what xcodegen generates (what CI checks)
	@git diff --quiet -- ios/NorseMixology.xcodeproj || { \
	  git diff --stat -- ios/NorseMixology.xcodeproj; \
	  echo "error: ios/NorseMixology.xcodeproj was stale; commit the regenerated project" >&2; exit 1; }

strings: ## Refresh Localizable.xcstrings from the last build's extracted strings (build in Xcode first)
	ios/scripts/sync-strings.sh $(DERIVED_DATA)

icons: ## Render the app icon and launch mark PNGs from the SVG masters in ios/design/ (needs rsvg-convert)
	ios/scripts/render-icons.sh

# --- Build and test ----------------------------------------------------------

test: test-swift ## Run the tests

test-swift: ## Run NorseMixologyCore's Swift tests (macOS)
	cd ios/Packages/NorseMixologyCore && swift test

build: ## Build the iOS app for the simulator, unsigned (what CI builds)
	cd ios && xcodebuild -quiet -project NorseMixology.xcodeproj -scheme NorseMixology \
	  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build

android: ## Build the Android debug app (parked; see README)
	cd android && ./gradlew :app:assembleDebug

check: catalog-check check-project ## Run the checks CI runs, except the build and Swift tests
