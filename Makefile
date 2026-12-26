SHELL := /bin/sh
.DEFAULT_GOAL := help

CACHE_DIR := .cache

ISO_PATH  ?= $(CACHE_DIR)/void-live-aarch64.iso

.PHONY: help download create start stop status destroy clean

help:
	@echo "Usage: make <target>"
	@echo ""
	@echo "  download  Download and verify the Void Linux ISO"
	@echo "  create    Create a Void Linux VM"
	@echo "  start     Start the VM"
	@echo "  stop      Stop the VM"
	@echo "  status    Show the VM status"
	@echo "  destroy   Delete the VM and its data"
	@echo "  clean     Remove cached files"
	@echo "  up        Create, start and install the VM"
	@echo "  provision Install and configure the development environment"

VOID_RELEASE ?= 20250202
VOID_MIRROR  ?= https://repo-default.voidlinux.org/live/current

VOID_ISO_NAME := void-live-aarch64-$(VOID_RELEASE)-base.iso
VOID_ISO_URL  := $(VOID_MIRROR)/$(VOID_ISO_NAME)

VOID_ISO_SHA256 ?= 29516e4c7085a49c2e288aafe143d402a6bcda7271f711f1559ad0c1b9cc1a79

.PHONY: download

download:
	@set -eu; \
	dest="$(ISO_PATH)"; \
	if [ -f "$$dest" ]; then \
		echo "ISO already cached: $$dest"; \
		printf '%s  %s\n' "$(VOID_ISO_SHA256)" "$$dest" \
			| shasum -a 256 -c -; \
		exit 0; \
	fi; \
	mkdir -p "$$(dirname "$$dest")"; \
	tmp=$$(mktemp "$$dest.part.XXXXXX"); \
	trap 'rm -f "$$tmp"' EXIT; \
	echo "Downloading $(VOID_ISO_NAME)..."; \
	curl --fail --location --retry 3 \
		--output "$$tmp" \
		"$(VOID_ISO_URL)"; \
	printf '%s  %s\n' "$(VOID_ISO_SHA256)" "$$tmp" \
		| shasum -a 256 -c -; \
	mv "$$tmp" "$$dest"; \
	echo "ISO downloaded: $$dest"

VM_NAME       ?= void-linux
VM_CPU        ?= 4
VM_MEMORY_MIB ?= 4096
VM_DISK_MIB   ?= 32768

SSH_PORT ?= 2222

create: download
	@osascript host/create-vm.applescript \
		"$(VM_NAME)" \
		"$(abspath $(ISO_PATH))" \
		"$(VM_CPU)" \
		"$(VM_MEMORY_MIB)" \
		"$(VM_DISK_MIB)" \
		"$(SSH_PORT)"

start:
	@osascript host/start-vm.applescript "$(VM_NAME)"

stop:
	@osascript host/stop-vm.applescript "$(VM_NAME)"

status:
	@osascript host/status-vm.applescript "$(VM_NAME)"

destroy:
	@set -eu; \
	printf 'Delete VM %s and all its data? [y/N] ' "$(VM_NAME)"; \
	read -r answer; \
	case "$$answer" in \
		y|Y|yes|YES) ;; \
		*) echo "Aborted"; exit 1 ;; \
	esac; \
	osascript host/destroy-vm.applescript "$(VM_NAME)"; \
	echo "VM destroyed"

clean:
	@rm -rf "$(CACHE_DIR)"

.PHONY: eject
eject:
	osascript host/eject-iso.applescript "$(VM_NAME)"

VM_HOSTNAME ?= $(VM_NAME)
VM_USERNAME ?= thara
GITHUB_USERNAME ?= thara

.PHONY: install
install:
	bash host/install.sh \
		"$(VM_NAME)" \
		"$(SSH_PORT)" \
		"$(VM_HOSTNAME)" \
		"$(VM_USERNAME)" \
		"$(GITHUB_USERNAME)"

.PHONY: up
up:
	$(MAKE) create
	$(MAKE) start
	$(MAKE) install

.PHONY: ssh
ssh:
	ssh -p "$(SSH_PORT)" "$(VM_USERNAME)@127.0.0.1"

.PHONY: provision
provision:
	scp -P "$(SSH_PORT)" guest/provision.sh "$(VM_USERNAME)@127.0.0.1:/tmp/provision.sh"
	ssh -t -p "$(SSH_PORT)" "$(VM_USERNAME)@127.0.0.1" 'bash /tmp/provision.sh && rm /tmp/provision.sh'
