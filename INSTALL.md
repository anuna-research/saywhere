# Installation Guide

## Installing GNU Guile

SayWhere requires GNU Guile 3.0 or later. Here's how to install it on different systems:

### macOS

```bash
# Using Homebrew
brew install guile

# Using MacPorts
sudo port install guile
```

### Ubuntu/Debian

```bash
# Install Guile
sudo apt update
sudo apt install guile-3.0 guile-3.0-dev

# Verify installation
guile --version
```

### CentOS/RHEL/Fedora

```bash
# Fedora
sudo dnf install guile guile-devel

# CentOS/RHEL (enable EPEL first)
sudo yum install epel-release
sudo yum install guile guile-devel
```

### Windows

1. Install [MSYS2](https://www.msys2.org/)
2. Open MSYS2 terminal and run:
```bash
pacman -S mingw-w64-x86_64-guile
```

### Build from Source

```bash
# Download and build Guile
wget https://ftp.gnu.org/gnu/guile/guile-3.0.9.tar.xz
tar xf guile-3.0.9.tar.xz
cd guile-3.0.9
./configure
make
sudo make install
```

## Running SayWhere

Once Guile is installed:

```bash
# Clone the repository
git clone https://codeberg.org/anuna/saywhere.git
cd saywhere

# Verify everything works
make verify

# Start the server
make server
```

## Available Make Targets

- `make help` - Show all available commands
- `make check` - Verify Guile installation
- `make test` - Run all tests
- `make test-simple` - Quick integration test
- `make server` - Start web server on port 8000
- `make server PORT=3000` - Start on custom port
- `make clean` - Clean compiled files
- `make example` - Show encoding example
- `make wordlist-info` - Show wordlist statistics

## Troubleshooting

### "guile: command not found"
- Guile is not installed or not in your PATH
- Follow installation instructions above

### "no code for module" errors
- Make sure you're running commands from the project root directory
- The `GUILE_LOAD_PATH` is automatically set by the Makefile

### Port already in use
- Change the port: `make server PORT=8001`
- Kill existing process: `lsof -ti:8000 | xargs kill`

### Permission denied on Unix socket
- Try a different port above 1024
- Check firewall settings

For more help, see the main [README.md](README.md) or check the [issues](https://codeberg.org/anuna/saywhere/issues).
