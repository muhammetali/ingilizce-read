# Every command of the project. `make -j4 check` runs the independent parts side by side.
# CI installs the version of .fvmrc by itself and sets these two.
export FLUTTER ?= fvm flutter
export DART ?= fvm dart
DART_PACKAGES := mobile packages/api_client packages/design_system packages/design_system/example packages/reader
export APP_VERSION := $(shell git rev-parse --short HEAD)
COMPOSE := docker compose
BACKUPS ?= $(HOME)/litline-backups
# --build: a changed uv.lock reaches the container without anyone having to remember it.
WEB_RUN := $(COMPOSE) run --rm -T --build --quiet-build web
WORKER_RUN := $(COMPOSE) run --rm -T --build --quiet-build worker
REPO_ACCESS := ro
REPO_RUN = $(COMPOSE) run --rm -T --no-deps --build --quiet-build -v "$(CURDIR):/repo:$(REPO_ACCESS)" -w /repo web

.DEFAULT_GOAL := help
.PHONY: help setup env up down logs database migrate seed-curriculum seed-voices seed-config demo-content backup restore backup-test live-images rehearsal deploy-prod fetch-backup daily-copy daily-copy-off keys-backup keys-check keys-restore makemigrations admin shell lock lint format gen gen-check contract-check client-check test worker-test browser-test tools-test panel-test watch-test watchman caddy-test check mobile-check mobile-get mobile-format mobile-analyze ads-test store-screens store-pictures store-build store-release store-try showcase ios-test preview-test pictures pictures-check screens ssot-check source-check mobile-env mobile-run seed seed-check dart-gen dart-gen-check $(DART_PACKAGES:%=test-%)

help: ## List the commands
	@awk -F ':.*## ' '/^[a-z-]+:.*## / {printf "  %-16s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

setup: env ## First run: .env, images, database
	$(COMPOSE) build
	$(MAKE) migrate
	$(MAKE) seed-curriculum
	$(MAKE) seed-voices
	$(MAKE) seed-config
	@echo "Ready. Start it with 'make up'; create an admin user with 'make admin'."

env:
	tools/make_env.sh

up: env ## Start the environment on http://localhost:8080
	$(COMPOSE) up -d --build --wait
	$(COMPOSE) restart worker # unlike the web server it does not notice changed code

down: ## Stop the environment; the data stays
	$(COMPOSE) down

logs: ## Follow the logs
	$(COMPOSE) logs -f --tail=100

database: env
	$(COMPOSE) up -d --wait postgres

migrate: database ## Apply the database migrations
	$(WEB_RUN) python manage.py migrate

seed-curriculum: database ## Add the missing languages, levels, grammar topics and basic words
	$(WEB_RUN) python manage.py seed_curriculum

seed-voices: database ## Add the missing voices
	$(WEB_RUN) python manage.py seed_voices

seed-config: database ## Add the missing settings of the app
	$(WEB_RUN) python manage.py seed_remote_config

demo-content: database ## Produce and publish two example stories (a few minutes: the voices are real)
	$(WORKER_RUN) python manage.py make_demo_content

backup: env ## Save the database and the files in a new folder below BACKUPS (~/litline-backups)
	tools/backup.sh "$(BACKUPS)"

restore: env ## Put a backup in the place of what is there now: make restore FROM=<folder>
	@test -d "$(FROM)" || { echo "Say which one: make restore FROM=$(BACKUPS)/<folder>"; exit 1; }
	tools/restore.sh "$(FROM)"

backup-test: env ## Back an environment up, throw it away and restore it (not this one)
	$(COMPOSE) build --quiet web
	tools/backup_test.sh

# Always the same tag, so that they do not pile up.
live-images rehearsal: export IMAGES := litline-live
live-images rehearsal: export APP_VERSION := local
live-images: ## Build the images of the live server, for this computer
	docker buildx bake -f infra/docker/live.hcl

rehearsal: live-images env ## Play a release through on a pretend server: install, fail, go back, restart, remove
	tools/rehearsal.sh

deploy-prod: ## Put this commit on the live server; only when its owner asks for it (SERVER=<name in ~/.ssh/config>)
	python3 tools/deploy_prod.py

fetch-backup: ## Bring the newest nightly backup of the live server into BACKUPS/server (SERVER=<name in ~/.ssh/config>)
	tools/fetch_backup.sh "$(BACKUPS)/server"

daily-copy: ## Fetch it every day from now on, on a Mac (SERVER=<name in ~/.ssh/config>)
	python3 tools/daily_copy.py

daily-copy-off: ## No longer fetch it every day; the copies stay
	python3 tools/daily_copy.py off

keys-backup: ## Lock the keys and settings that are in no repository into one file, for a place outside of this computer
	python3 tools/keys_backup.py backup

keys-check: ## Prove that the key on the clipboard opens that file and that it holds what is here now
	python3 tools/keys_backup.py check

keys-restore: ## Put the files of such a backup where they are missing: make keys-restore FROM=<file>
	python3 tools/keys_backup.py restore $(or $(FROM),$(error Give the file: make keys-restore FROM=<file>))

makemigrations: database ## Write migrations for changed models
	$(WEB_RUN) python manage.py makemigrations

admin: database ## Create an admin user (asks for a password)
	$(COMPOSE) run --rm web python manage.py createsuperuser

shell: database ## Open the Django shell
	$(COMPOSE) run --rm web python manage.py shell

lock: env ## Update uv.lock to the newest allowed versions
	$(COMPOSE) run --rm -T --no-deps web uv lock --upgrade

lint: env ## Lint and format check of the Python code
	$(REPO_RUN) sh -c "ruff check backend tools && ruff format --check backend tools"

format: REPO_ACCESS := rw
format: env ## Format the Python code
	$(REPO_RUN) sh -c "ruff format backend tools && ruff check --fix backend tools && ruff format backend tools"

gen: REPO_ACCESS := rw
gen: database mobile-get ## Write the generated files: the contract, its Dart classes, the app's database code and texts
	$(WEB_RUN) python manage.py export_openapi > contracts/openapi.json.new
	mv contracts/openapi.json.new contracts/openapi.json
	cd packages/api_client && $(DART) run swagger_parser -f swagger_parser.yaml && $(DART) run tool/published.dart
	tools/dart_gen.sh
	$(REPO_RUN) python tools/site_brand.py

gen-check: contract-check client-check dart-gen-check ## The generated files are the ones the code gives now

contract-check: database
	$(WEB_RUN) python manage.py export_openapi | diff -u contracts/openapi.json - || { echo "Run 'make gen'."; exit 1; }

client-check: mobile-get
	cd packages/api_client && $(DART) run swagger_parser --check -f swagger_parser.yaml && $(DART) run tool/published.dart --check \
		|| { echo "Run 'make gen'."; exit 1; }

dart-gen-check: mobile-get
	tools/dart_gen.sh --check

ssot-check: gen-check source-check ## Every fact has one source, nothing looks like a secret

source-check: env
	git ls-files -z --cached --others --exclude-standard | $(REPO_RUN) python tools/ssot_check.py

test: database ## Tests of the backend
	$(WEB_RUN) pytest -q -n 4 -m "not worker and not browser"

worker-test: database ## Tests that need the packages of the worker
	$(WORKER_RUN) pytest -q -m worker

browser-test: database ## Tests of the review page in a real browser
	$(COMPOSE) run --rm -T --build --quiet-build browser

tools-test: env ## Tests of the scripts in tools/
	$(REPO_RUN) pytest -q -p no:django -p no:cacheprovider -o pythonpath=tools tools

panel-test: ## Tests of the script of the review page
	docker run --rm -v "$(CURDIR):/repo:ro" -w /repo node:26-alpine node --test backend/apps/review/tests/review.test.mjs

watch-test: ## Tests of the watchman of the live site
	docker run --rm -v "$(CURDIR)/infra/watch:/watch:ro" -w /watch node:26-alpine node --test

watchman: watch-test ## Put the watchman of the live site at Cloudflare (needs infra/watch/.env)
	cd infra/watch && wrangler deploy --secrets-file .env

caddy-test: ## The pages of the site and the cache rules of the published files
	docker run --rm -v "$(CURDIR)/infra/caddy:/etc/caddy:ro" -v "$(CURDIR)/site:/srv/site:ro" caddy:2-alpine sh /etc/caddy/test.sh

check: lint ssot-check test worker-test browser-test tools-test panel-test watch-test caddy-test backup-test mobile-check pictures-check ## Run every check and every test

mobile-check: mobile-format mobile-analyze seed-check $(DART_PACKAGES:%=test-%) ## Format, analysis and tests of the Dart code

mobile-get:
	$(FLUTTER) pub get --enforce-lockfile

mobile-format: mobile-get
	find mobile packages \( -name build -o -name .dart_tool \) -prune -o -name '*.dart' -print0 | \
	  xargs -0 $(DART) format --output=none --set-exit-if-changed

mobile-analyze: mobile-get
	$(FLUTTER) analyze --no-pub

$(DART_PACKAGES:%=test-%): test-%: mobile-get
	cd $* && $(FLUTTER) test --no-pub

mobile-env:
	@test -f mobile/env/dev.json || cp mobile/env/example.json mobile/env/dev.json

mobile-run: mobile-get mobile-env ## Start the app on a phone or simulator (DEVICE=<id> to choose one)
	cd mobile && $(FLUTTER) run --no-pub --dart-define-from-file=env/dev.json $(if $(DEVICE),-d $(DEVICE))

# The published files of this environment; `make seed ENV=prod` before a build for the shops.
seed: ENV := dev
seed: mobile-get mobile-env ## Put the first published stories into the app
	cd mobile && $(DART) run tool/seed.dart env/$(ENV).json

# Its tests run inside Flutter and would not notice a library that `dart run` cannot load.
seed-check: mobile-get
	mkdir -p mobile/build && cd mobile && $(DART) compile kernel --verbosity=error -o build/seed.dill tool/seed.dart

ios-test: mobile-get mobile-env ## Run the native tests of the iOS app on a simulator: make ios-test DEVICE=<id>
	cd mobile && $(FLUTTER) build ios --no-pub --simulator --debug --config-only --dart-define-from-file=env/dev.json
	cd mobile/ios && xcodebuild test -quiet -workspace Runner.xcworkspace -scheme Runner \
		-parallel-testing-enabled NO -derivedDataPath ../build/ios-test \
		-destination id=$(or $(DEVICE),$(error Give the simulator: make ios-test DEVICE=<id>))

preview-test: mobile-get mobile-env ## Try the preview mode on a phone or simulator with the local server: make preview-test DEVICE=<id>
	tools/preview_test.sh $(or $(DEVICE),$(error Give the phone or simulator: make preview-test DEVICE=<id>))

ads-test: mobile-get ## Show Google's sample ads on a phone or simulator and take pictures: make ads-test DEVICE=<id>
	tools/ads_test.sh $(or $(DEVICE),$(error Give the phone or simulator: make ads-test DEVICE=<id>))

store-screens: mobile-get ## Take the pictures of the app for the shops, with the published stories: make store-screens DEVICE=<id>
	rm -rf mobile/build/store/$(DEVICE)
	tools/look.sh $(or $(DEVICE),$(error Give the phone or simulator: make store-screens DEVICE=<id>)) store_test.dart build/store/$(DEVICE) \
		--dart-define-from-file=env/prod.json

store-pictures: ## Put the pictures for the shops together: make store-pictures DEVICE=<id of store-screens> SHAPE=play|iphone|ipad
	$(COMPOSE) build -q browser
	rm -rf mobile/build/shop/$(or $(SHAPE),$(error Give the shape: play, iphone or ipad)) && mkdir -p mobile/build/shop
	docker run --rm --network none -v "$(CURDIR):/repo:ro" -v "$(CURDIR)/mobile/build/shop:/out" -w /repo/tools -e HOME=/tmp \
		-e PYTHONDONTWRITEBYTECODE=1 litline-browser \
		python -m store.make_store /repo/mobile/build/store/$(or $(DEVICE),$(error Give the device that store-screens ran on)) $(SHAPE) /out/$(SHAPE)

store-build: mobile-get ## Build this commit for the shops with the values of the live app: make store-build PLATFORM=android|ios
	python3 tools/store_build.py $(or $(PLATFORM),$(error Give the shop: make store-build PLATFORM=android|ios))

store-release: mobile-get ## Raise the version, wait for the checks and build for both shops: make store-release [VERSION=1.1.0]
	python3 tools/store_release.py $(VERSION)

store-try: mobile-get ## Start the app of the shops on an Android phone, before it goes to Google Play: make store-try DEVICE=<id>
	python3 tools/store_try.py $(or $(DEVICE),$(error Give the phone: make store-try DEVICE=<id>))

showcase: mobile-get ## Open the page with every component in Chrome
	cd packages/design_system/example && $(FLUTTER) run --no-pub -d chrome

pictures: ## Take new pictures of the components; look at them before committing
	tools/pictures.sh --update

screens: mobile-get ## Take pictures of the screens of the app on every paper: mobile/build/screens
	rm -rf mobile/build/screens
	cd mobile && $(FLUTTER) test --no-pub --dart-define=SCREENS=true test

pictures-check: ## The components look like their pictures
	tools/pictures.sh
