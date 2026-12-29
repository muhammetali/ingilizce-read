# Every command of the project. `make -j4 check` runs the independent parts side by side.
FLUTTER := fvm flutter
DART := fvm dart
DART_PACKAGES := packages/design_system packages/reader spike/reader_app
SPIKE_RUN := docker run --rm -v "$(CURDIR)/spike:/spike" litline-spike

.DEFAULT_GOAL := help
.PHONY: help check mobile-check mobile-get mobile-format mobile-analyze spike-image spike-test $(DART_PACKAGES:%=test-%)

help: ## List the commands
	@awk -F ':.*## ' '/^[a-z-]+:.*## / {printf "  %-16s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

check: mobile-check spike-test ## Run every check and every test

mobile-check: mobile-format mobile-analyze $(DART_PACKAGES:%=test-%) ## Format, analysis and tests of the Dart code

mobile-get:
	$(FLUTTER) pub get --enforce-lockfile

mobile-format:
	$(DART) format --output=none --set-exit-if-changed packages spike/reader_app

mobile-analyze: mobile-get
	$(FLUTTER) analyze --no-pub

$(DART_PACKAGES:%=test-%): test-%: mobile-get
	cd $* && $(FLUTTER) test --no-pub

spike-image:
	docker build -q -t litline-spike spike

spike-test: spike-image ## Tests of the trial scripts
	$(SPIKE_RUN) python -m pytest -q -p no:cacheprovider
