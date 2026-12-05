# Ruby on Rails application workflow

This is the project-level setup, run, and test workflow for Ruby on Rails 8 web applications using
SQLite, Hotwire (Turbo and Stimulus), Importmap, and Minitest.

| tool or component | requirement | source | role |
| --- | --- | --- | --- |
| Ruby | 3.2 or newer | Homebrew / OS package / version manager | language runtime |
| Bundler | 2.x | Ruby standard library / RubyGems | gem dependency lock and execution |
| Rails | 8.0 or newer | RubyGems (`gem install rails`) | web framework and CLI (`bin/rails`) |
| SQLite3 | 3.x | platform package manager | default database engine |

## Platform setup

macOS ships an older system Ruby (`/usr/bin/ruby`) that is not compatible with modern Rails.
Install current Ruby via Homebrew and place its keg-only `bin` directory and gem `bin` directory
ahead of `/usr/bin` in `PATH`:

```bash
brew install ruby sqlite
export PATH="/opt/homebrew/opt/ruby/bin:$PATH"
export PATH="$(gem env gemdir)/bin:$PATH"
gem install rails
```

On Ubuntu/Debian, install Ruby development headers and SQLite libraries before installing Rails
(or manage Ruby versions with `mise` / `rbenv`):

```bash
sudo apt-get install -y ruby-full build-essential libyaml-dev libsqlite3-dev sqlite3
gem install rails
```

## Create, run, and test

Create a new Rails 8 application (SQLite, Importmap, and Hotwire are defaults):

```bash
rails new my_app
cd my_app
```

For an existing repository, install locked gems, prepare the database, and run the test suite:

```bash
bundle install
bin/rails db:prepare
bin/rails test
```

Start the local development server (port 3000 by default):

```bash
bin/dev
# or, when no asset watcher is needed:
bin/rails server
```

Keep `Gemfile.lock` committed so deployments and other workstations resolve the exact same gem
versions. Run `bundle exec` (or `bin/rails`) rather than bare system binaries so project-locked
gems are used.

## Deployment notes

Rails 8 ships with **Thruster** (HTTP/2 + asset caching proxy in front of Puma) and **Kamal** for
containerized deployment, and supports SQLite in production:

- Store `config/master.key` outside git (or pass `RAILS_MASTER_KEY` in the environment).
- Mount `storage/` on a persistent volume when deploying SQLite in a container so database files
  survive container restarts.
- Run `bin/rails db:migrate` as part of release startup (or via `docker-entrypoint`).

## Inspect versions and paths

```bash
command -v ruby bundle rails sqlite3
ruby -v && bundle -v && rails -v && sqlite3 --version
```
