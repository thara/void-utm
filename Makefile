SHELL := /bin/sh
.DEFAULT_GOAL := help

CACHE_DIR := .cache
STATE_DIR := .state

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

VM_ID_FILE := $(STATE_DIR)/vm-id

create: download
	@set -eu; \
	if [ -e "$(VM_ID_FILE)" ]; then \
		echo "VM state already exists: $(VM_ID_FILE)"; \
		exit 1; \
	fi; \
	if [ ! -f "$(ISO_PATH)" ]; then \
		echo "ISO not found: $(ISO_PATH)"; \
		exit 1; \
	fi; \
	mkdir -p "$(STATE_DIR)"; \
	vm_id=$$(osascript host/create-vm.applescript \
		"$(VM_NAME)" \
		"$(abspath $(ISO_PATH))" \
		"$(VM_CPU)" \
		"$(VM_MEMORY_MIB)" \
		"$(VM_DISK_MIB)"); \
	test -n "$$vm_id"; \
	printf '%s\n' "$$vm_id" > "$(VM_ID_FILE)"; \
	echo "VM created: $(VM_NAME) ($$vm_id)"

start:
	@test -s "$(VM_ID_FILE)"
	@osascript host/start-vm.applescript \
		"$$(cat "$(VM_ID_FILE)")"

stop:
	@test -s "$(VM_ID_FILE)"
	@osascript host/stop-vm.applescript \
		"$$(cat "$(VM_ID_FILE)")"

status:
	@if [ -s "$(VM_ID_FILE)" ]; then \
		osascript host/status-vm.applescript \
			"$$(cat "$(VM_ID_FILE)")"; \
	else \
		echo "absent (local state)"; \
	fi

destroy:
	@set -eu; \
	if [ ! -s "$(VM_ID_FILE)" ]; then \
		echo "No managed VM found"; \
		exit 1; \
	fi; \
	vm_id=$$(cat "$(VM_ID_FILE)"); \
	printf 'Delete VM %s and all its data? [y/N] ' "$$vm_id"; \
	read -r answer; \
	case "$$answer" in \
		y|Y|yes|YES) ;; \
		*) echo "Aborted"; exit 1 ;; \
	esac; \
	osascript host/destroy-vm.applescript "$$vm_id"; \
	rm -f "$(VM_ID_FILE)"; \
	echo "VM destroyed"

clean:
	@if [ -e "$(VM_ID_FILE)" ]; then \
		echo "Destroy the VM before cleaning its ISO cache"; \
		exit 1; \
	fi
	@rm -rf "$(CACHE_DIR)"

.PHONY: eject
eject:
	osascript host/eject-iso.applescript "$(VM_NAME)"

SSH_PORT ?= 2222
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
