# Validation and docs generation for this registry. The same targets are run locally and in CI.

SHELL := /usr/bin/env bash

# The weaver version and the shared weaver packages are pinned in versions.env
include versions.env

# Manifests whose dependencies check-policies verifies for schema_url/registry_path agreement.
MANIFESTS := model/manifest.yaml

# The shared policy pack and docs template, both from the weaver packages commit in versions.env.
POLICIES := $(WEAVER_PACKAGES_URL)@$(WEAVER_PACKAGES_REF)[policies/check]
DOCS_TEMPLATES := $(WEAVER_PACKAGES_URL)@$(WEAVER_PACKAGES_REF)[templates/docs]

# Deprecated definitions stay documented, in a Deprecated section of each page, until removed.
DOCS_PARAMS := --param exclude_deprecated=false

# towncrier is pinned in changelog.d/uv.lock and run through uv.
TOWNCRIER := PYTHONUTF8=1 uv run --project changelog.d --locked towncrier
TOWNCRIER_CONFIG := changelog.d/towncrier.toml

# Branch that changelog-check compares against.
CHANGELOG_BASE ?= origin/main

.PHONY: all check-policies generate-docs generate-all package changelog-check \
	changelog-preview changelog-build install-weaver check-weaver check-uv clean help

# Default: validate, then regenerate everything this repo owns.
all: check-policies generate-all

# Validate the model: schema validation, resolution of upstream dependencies, and the shared
# OpenTelemetry policy pack (naming conventions, attribute type rules, stability requirements).
# Needs network access to fetch the dependencies pinned in model/manifest.yaml and the policy
# pack pinned in versions.env.
#
# Two guards wrap the weaver run:
# - A dependency's schema_url identifies the registry and version, but its registry_path is what
#   weaver actually fetches, and weaver never checks that the two agree. Wherever a registry_path
#   pins a release tag, the schema_url must name the same version. Branch refs have no version to
#   compare, so they are skipped.
# - When the dependency tree requests one registry at different versions (e.g. this registry and
#   one of its dependencies both depend on core), weaver uses the highest and only warns.
#   Treat that as a failure, so the versions declared in model/manifest.yaml are the ones in use.
check-policies: check-weaver
	@set -e; \
	mismatches="$$(awk "$$DEPENDENCY_VERSION_MISMATCHES" $(MANIFESTS))"; \
	if [[ -n "$$mismatches" ]]; then \
	  echo "error: dependency schema_url and registry_path name different releases:" >&2; \
	  echo "$$mismatches" >&2; \
	  echo "Update both fields together." >&2; \
	  exit 1; \
	fi
	@mkdir -p .build
	@set -o pipefail; \
	weaver registry check \
	  -r model \
	  --v2 \
	  --policy "$(POLICIES)" 2>&1 | tee .build/check.log
	@if grep -q "Selected version" .build/check.log; then \
	  echo "error: dependencies request different versions of the same registry (see above)." >&2; \
	  echo "Align the version in model/manifest.yaml with the one its other dependents request." >&2; \
	  exit 1; \
	fi

# Regenerate the committed markdown under docs/ from the model with the shared docs/markdown
# template. Needs network access. CI fails on docs drift, so run this before submitting model
# changes or a weaver packages bump, and commit the result.
#
# docs/registry/ is generated whole. The template gives attribute groups no pages, so
# docs/attribute-groups.md is hand-written with one `<!-- weaver -->` marker per public group, and
# update-markdown fills them in. A new public group needs a marker there.
generate-docs: check-weaver
	rm -rf docs/registry
	weaver registry generate -r model --v2 --templates "$(DOCS_TEMPLATES)" $(DOCS_PARAMS) \
	  markdown docs/registry
	weaver registry update-markdown -r model --v2 --templates "$(DOCS_TEMPLATES)" $(DOCS_PARAMS) \
	  --target markdown docs

# Every regeneration this repo owns. CI checks that committed output matches this.
generate-all: generate-docs

# Produce the publication manifest and resolved registry under .build/package/. The version is the
# last segment of the schema_url in model/manifest.yaml, and the resolved-registry URI baked into
# the artifacts points at that version's GitHub release, which is where consumers fetch it from.
package: check-weaver
	@set -eu; \
	version="$$(awk '/^schema_url:/ { n = split($$2, parts, "/"); print parts[n]; exit }' model/manifest.yaml)"; \
	repo_url="$$(git remote get-url origin)"; \
	repo_url="$${repo_url%.git}"; \
	case "$$repo_url" in \
	  git@github.com:*) repo_url="https://github.com/$${repo_url#git@github.com:}" ;; \
	esac; \
	rm -rf .build/package; \
	weaver registry package \
	  -r model \
	  --v2 \
	  --resolved-registry-uri "$$repo_url/releases/download/v$$version/resolved.yaml" \
	  -o .build/package; \
	echo "packaged version $$version -> .build/package"

# Fail unless this branch adds a changelog fragment under changelog.d/ relative to CHANGELOG_BASE.
# CI runs this on pull requests that are not exempt. See changelog.d/README.md.
changelog-check: check-uv
	$(TOWNCRIER) check --config $(TOWNCRIER_CONFIG) --compare-with $(CHANGELOG_BASE)

# Print the CHANGELOG.md section the pending fragments would render to, without changing anything.
changelog-preview: check-uv
	@set -eu; \
	version="$$(awk '/^schema_url:/ { n = split($$2, parts, "/"); print parts[n]; exit }' model/manifest.yaml)"; \
	$(TOWNCRIER) build --config $(TOWNCRIER_CONFIG) --draft --version "v$$version"

# Render the pending fragments into CHANGELOG.md as the next release's section and delete them. Run
# in the release-prep PR (see RELEASING.md). The version is the last segment of the schema_url in
# model/manifest.yaml, so bump that first.
changelog-build: check-uv
	@set -eu; \
	version="$$(awk '/^schema_url:/ { n = split($$2, parts, "/"); print parts[n]; exit }' model/manifest.yaml)"; \
	$(TOWNCRIER) build --config $(TOWNCRIER_CONFIG) --yes --version "v$$version"

# Install the weaver version pinned in versions.env into ~/.local/bin.
install-weaver:
	scripts/install-weaver.sh

# Fail if weaver is not on PATH; warn if it is not the version pinned in versions.env.
check-weaver:
	@command -v weaver >/dev/null 2>&1 || { \
	  echo "error: weaver not found on PATH. Run 'make install-weaver' to install the pinned" >&2; \
	  echo "version, or put a release binary from https://github.com/open-telemetry/weaver/releases on PATH." >&2; \
	  exit 1; \
	}
	@installed="$$(weaver --version | awk '{print $$2}')"; \
	if [[ "$$installed" != "$(WEAVER_VERSION:v%=%)" ]]; then \
	  echo "warning: weaver $$installed installed, but this repo pins $(WEAVER_VERSION:v%=%) (see versions.env)." >&2; \
	fi

# Fail if uv is not on PATH. It installs the towncrier version locked in changelog.d/uv.lock.
check-uv:
	@command -v uv >/dev/null 2>&1 || { \
	  echo "error: uv not found on PATH. Install it from https://docs.astral.sh/uv/ to run towncrier." >&2; \
	  exit 1; \
	}

# Remove build output only. docs/ is generated but committed, so it is left alone
clean:
	rm -rf .build

help:
	@echo "check-policies  validate the model (schema + dependencies + policies)"
	@echo "generate-docs   regenerate committed markdown under docs/"
	@echo "generate-all    run every regeneration this repo owns"
	@echo "package         produce the publication artifacts under .build/package/"
	@echo "changelog-check    check that this branch adds a changelog fragment"
	@echo "changelog-preview  print the changelog section the pending fragments render to"
	@echo "changelog-build    render the pending fragments into CHANGELOG.md (release prep)"
	@echo "install-weaver  install the weaver version pinned in versions.env"
	@echo "clean           remove build output"

# awk program for the schema_url/registry_path guard in check-policies: prints one line per
# dependency whose tag-pinned registry_path names a different version than its schema_url.
define DEPENDENCY_VERSION_MISMATCHES
FNR == 1 { url = "" }
/^[[:space:]]*- schema_url:/ { url = $$3; next }
/^[[:space:]]*registry_path:/ && url != "" {
  if (match($$2, /@v[0-9][^[]*\[/)) {
    tag = substr($$2, RSTART + 2, RLENGTH - 3)
    n = split(url, parts, "/")
    if (parts[n] != tag) print "  " FILENAME ": schema_url " url " vs registry_path " $$2
  }
  url = ""
}
endef
export DEPENDENCY_VERSION_MISMATCHES
