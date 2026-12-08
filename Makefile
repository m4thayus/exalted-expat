.PHONY: check lint format format-check test

check: lint format-check test

lint:
	luacheck .

format:
	stylua .

format-check:
	stylua --check .

test:
	tools/test.sh
