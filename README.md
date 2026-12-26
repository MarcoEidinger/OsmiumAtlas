<div>
  <p align="center">
    <img width=40% src="https://user-images.githubusercontent.com/4176826/148623885-7c6278c1-9a63-4547-83ea-10940f41549e.jpg" alt="Atlas" />
    </br>
  </p>
  <hr>
</div>

Codename *Osmium Atlas* represents my work creating a command line tool, written in Swift,  to verify the feeds listed in the [iOS Dev Directory](https://iosdevdirectory.com/).

The command line tool is named `iosdevdirectory` and part of the Swift package stored in this repository.

## Usage

```
$ swift run iosdevdirectory check-en-dev
```

The command above will print a JSON object containing development feeds (a.k.a blogs), written in the English language and listed in the [iOS Dev Directory](https://iosdevdirectory.com/) with their most recent feed item (a.k.a blog post or article).

Blogs without Atom/RSS/JSON feed will not be included in the result set. 

The result set is sorted by date in descending order.

You can pipe the results into a new file

```
$ swift run iosdevdirectory > latestBlogs.json   # exits with a non-zero status (and an error on stderr) if the result could not be determined
```

Example of result set (in January 2022)

```json
{
  "sites": [
    {
      "author": "Marco Eidinger",
      "title": "SwiftyTech",
      "site_url": "https://blog.eidinger.info/",
      "feed_url": "https://blog.eidinger.info/rss.xml",
      "most_recent_article": {
        "title": "Visualize your keystrokes on screenshots or videos",
        "url": "https://blog.eidinger.info/visualize-your-keystrokes-on-screenshots-or-videos",
        "published_date": "01/06/2022"
      }
    }
  ],
  "stats": {
    "sites_total": 1,
    "sites_with_article": 1,
    "sites_active_30d": 1,
    "sites_active_30d_in_percentage": 100,
    "sites_active_60d": 1,
    "sites_active_60d_in_percentage": 100,
    "sites_active_90d": 1,
    "sites_active_90d_in_percentage": 100
  }
}
```

### How the stats are calculated

- `sites_total` is the number of blogs for which a feed URL is listed in the directory (blogs without feed URL are not counted). It is the denominator of all percentages.
- `sites_with_article` is the number of those blogs for which a most recent article could be determined. Only these blogs are listed in `sites`. Blogs with an unreachable or unparsable feed, or without any dated article, are counted as *not active*.
- `sites_active_Nd` is the number of blogs whose most recent article was published within the last N days. Percentages are rounded to whole numbers.
- The most recent article is the newest item by date. Items without a date or dated in the future are ignored. If an item has no `pubDate` / `published` / `date_published`, the fallbacks `dc:date` / `updated` / `date_modified` are used.
- Dates are printed as `MM/dd/yyyy` in UTC.

P.S.: Sub command `check-en-dev` can be ommited as it is the default.

## Installation
### Using [Mint](https://github.com/yonaskolb/mint)

```
$ mint install MarcoEidinger/OsmiumAtlas
```

### Installing from source

You can also build and install from source by cloning this project and running
`make install` (macOS 12 or later, Xcode 16 or later).

Manually
Run the following commands to build and install manually:

```
$ git clone https://github.com/MarcoEidinger/OsmiumAtlas.git
$ cd OsmiumAtlas
$ make install
```

### Linux

The package also builds and runs on Linux. Install a [Swift toolchain](https://www.swift.org/install/linux/) (Swift 6.0 or later; the CI uses Swift 6.2) and run

```
$ git clone https://github.com/MarcoEidinger/OsmiumAtlas.git
$ cd OsmiumAtlas
$ swift build -c release
$ .build/release/iosdevdirectory check-en-dev
```

or, to install the binary into `/usr/local/bin` (use `prefix=` to choose another location):

```
$ make install            # may require write permissions for /usr/local/bin
$ make install prefix=$HOME/.local
```

If you do not want to install Swift locally, use the official Docker image (the same one used by the CI):

```
$ docker run --rm -v "$PWD":/src -w /src swift:6.2 swift run iosdevdirectory check-en-dev
```

## Continuous Integration

The GitHub Actions workflow [`swift.yml`](.github/workflows/swift.yml) builds the package and runs the tests on every push to `main`/`dev` and on every pull request. It runs on Linux (`ubuntu-latest`, inside the `swift:6.2` container), so you can reproduce a CI run locally with

```
$ docker run --rm -v "$PWD":/src -w /src swift:6.2 bash -c "swift build -v && swift test -v"
```

## Logging

Per default only errors and warnings are logged into the log file (e.g. feeds that cannot be fetched or that have no article with a usable date). You can enable detailed logging with argument `--debug`.

```
$ swift run iosdevdirectory check-en-dev --debug
```

You can tail the log file with `tail -f /tmp/iosdevdirectory.log`

## Credits

Special thanks to
- [Dave Verwer](https://twitter.com/daveverwer) who put together and maintains the iOS Dev Directory
- [Nuno Dias](https://github.com/nmdias) who created `FeedKit`

## License

This project is released under the MIT license.
