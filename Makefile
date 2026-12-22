VERSION ?= dev
LDFLAGS := -ldflags "-X main.version=$(VERSION)"
BINARY := goback
SIGN_IDENTITY ?= Developer ID Application: Mark Sjurseth (RR3C36U9G4)

build:
	go build $(LDFLAGS) -o $(BINARY) ./cmd/goback

test:
	go test -v ./...

clean:
	rm -rf dist/
	rm -f $(BINARY)

release: clean test
	@mkdir -p dist
	cp goback.1 dist/
	GOOS=linux   GOARCH=amd64 go build $(LDFLAGS) -o dist/$(BINARY) ./cmd/goback && \
		tar -czf dist/$(BINARY)-$(VERSION)-linux-amd64.tar.gz -C dist $(BINARY) goback.1 && rm dist/$(BINARY)
	GOOS=linux   GOARCH=arm64 go build $(LDFLAGS) -o dist/$(BINARY) ./cmd/goback && \
		tar -czf dist/$(BINARY)-$(VERSION)-linux-arm64.tar.gz -C dist $(BINARY) goback.1 && rm dist/$(BINARY)
	GOOS=darwin  GOARCH=amd64 go build $(LDFLAGS) -o dist/$(BINARY) ./cmd/goback && \
		tar -czf dist/$(BINARY)-$(VERSION)-darwin-amd64.tar.gz -C dist $(BINARY) goback.1 && rm dist/$(BINARY)
	GOOS=darwin  GOARCH=arm64 go build $(LDFLAGS) -o dist/$(BINARY) ./cmd/goback && \
		tar -czf dist/$(BINARY)-$(VERSION)-darwin-arm64.tar.gz -C dist $(BINARY) goback.1 && rm dist/$(BINARY)
	GOOS=windows GOARCH=amd64 go build $(LDFLAGS) -o dist/$(BINARY).exe ./cmd/goback && \
		cd dist && zip $(BINARY)-$(VERSION)-windows-amd64.zip $(BINARY).exe goback.1 && rm $(BINARY).exe
	rm dist/goback.1

DAEMON_APP := $(HOME)/Library/Application Support/goback/GobackDaemon.app

deploy: build install-man install-completion
	# Stop the daemon BEFORE overwriting the binary so Apple Silicon
	# in-kernel code-signing state stays valid.
	-launchctl bootout "gui/$$(id -u)/com.goback.daemon" 2>/dev/null
	cp $(BINARY) /usr/local/bin/
	@mkdir -p "$(DAEMON_APP)/Contents/MacOS" "$(DAEMON_APP)/Contents/Resources"
	cp $(BINARY) "$(DAEMON_APP)/Contents/MacOS/GobackDaemon"
	@if [ -f assets/AppIcon.icns ]; then cp assets/AppIcon.icns "$(DAEMON_APP)/Contents/Resources/AppIcon.icns"; fi
	@if security find-identity -v -p codesigning 2>/dev/null | grep -q "$(SIGN_IDENTITY)"; then \
		codesign --force --sign "$(SIGN_IDENTITY)" --identifier com.msjurset.goback --options runtime /usr/local/bin/$(BINARY); \
		codesign --force --deep --sign "$(SIGN_IDENTITY)" --options runtime "$(DAEMON_APP)"; \
	else \
		codesign --force --sign - /usr/local/bin/$(BINARY); \
		codesign --force --deep --sign - "$(DAEMON_APP)"; \
	fi
	launchctl bootstrap "gui/$$(id -u)" ~/Library/LaunchAgents/com.goback.daemon.plist

install-man:
	install -d /usr/local/share/man/man1
	install -m 644 goback.1 /usr/local/share/man/man1/goback.1

install-completion: build
	install -d ~/.oh-my-zsh/custom/completions
	./$(BINARY) completion zsh > ~/.oh-my-zsh/custom/completions/_goback

reauth-keychain:
	./scripts/reauth-keychain.sh

.PHONY: build test clean release deploy install-man install-completion reauth-keychain
