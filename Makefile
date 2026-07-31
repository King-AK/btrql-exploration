.PHONY: build up down run test clean

build:
	docker compose -f docker/compose.yml build

up:
	docker compose -f docker/compose.yml up -d

down:
	docker compose -f docker/compose.yml down

run:
	./scripts/run_btrql.sh $(ARGS)

test:
	./scripts/test_btrql.sh

test-advanced:
	./scripts/test_advanced_btrql.sh

test-complex:
	./scripts/test_complex_btrql.sh

test-replacements:
	./scripts/test_btrql_replacements.sh

clean:
	rm -rf workspace/input/*
