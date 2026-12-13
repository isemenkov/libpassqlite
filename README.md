libPasSQLite
============
It is delphi and object pascal bindings and wrapper around [SQLite library](https://www.sqlite.org). SQLite is library that implements a small, fast, self-contained, high-reliability, full-featured, SQL database engine.



### Table of contents

* [Requierements](#requirements)
* [Installation](#installation)
* [Usage](#usage)
* [Testing](#testing)
* [Benchmarks](#benchmarks)
* [Raw bindings](#raw-bindings)
* [Object wrapper](#object-wrapper)
* [Query builder](#query-builder)



### Requirements

* [SQLite](https://www.sqlite.org)
* [Embarcadero (R) Rad Studio](https://www.embarcadero.com)
* [Free Pascal Compiler](http://freepascal.org)
* [Lazarus IDE](http://www.lazarus.freepascal.org/) (optional)



Library is tested for 

- Embarcadero (R) Delphi 10.3 on Windows 7 Service Pack 1 (Version 6.1, Build 7601, 64-bit Edition)
- Embarcadero (R) Delphi 11.0 Version 28.0.42600.6491 on Windows 10 (Version 10.0, Build 19042, 64-bit Edition)
- FreePascal Compiler (3.2.0) and Lazarus IDE (2.0.10) on Ubuntu Linux 5.8.0-33-generic x86_64
- FreePascal Compiler (3.2.2) and SQLite 3.55.0 on Arch Linux x86_64



### Installation

Get the sources and add the *source* directory to the project search path. For FPC add the *source* directory to the *fpc.cfg* file.



### Usage

Clone the repository with its [pascalutils](https://github.com/isemenkov/pascalutils) and [libpasc-algorithms](https://github.com/isemenkov/libpasc-algorithms) submodules `git clone --recursive https://github.com/isemenkov/libpassqlite`.

Add the unit you want to use to the `uses` clause.



### Testing

A testing framework consists of the following ingredients:
1. Test runner project located in `unit-tests` directory.
2. Test cases (DUnit for Delphi and FPCUnit for FPC based) for raw bindings, object wrapper and query builder. 

Run the FPC tests from the command line:

```
cd unit-tests
mkdir -p lib
fpc -gh -gl -Cr -Co -Ci -Ct -Fu../source -Fu../source/sqlite3 -Fu../source/builder -Fu../pascalutils/source -Fu../libpasc-algorithms/source -FUlib -FE. libpassqlite_testproject.lpr
./libpassqlite_testproject
```

or build `libpassqlite_testproject.lpi` with `lazbuild`. The runner is a console application, `--suite=Regressions` runs only the regression tests. With `-gh` the heaptrc unit prints the number of unfreed memory blocks after the run, it must be 0. Regression test cases also fail when a single test leaves heap memory allocated.



### Benchmarks

```
cd benchmarks
mkdir -p lib
fpc -O3 -Fu../source -Fu../source/sqlite3 -Fu../source/builder -Fu../pascalutils/source -Fu../libpasc-algorithms/source -FUlib -FE. libpassqlite_benchmark.lpr
./libpassqlite_benchmark [scale]
```

Prints time, heap allocations per operation and heap bytes left allocated after each benchmark. All benchmarks use in-memory databases, `raw C API insert` is the baseline for the wrapper overhead.



### Raw bindings

[libpassqlite.pas](https://github.com/isemenkov/libpassqlite/blob/master/source/libpassqlite.pas) file contains the SQLite translated headers to use this library in pascal programs. You can find C API documentation at [SQLite website](https://www.sqlite.org/docs.html).

* [Create database](https://github.com/isemenkov/libpassqlite/wiki/Raw-bindings#create-database)
* [Run query](https://github.com/isemenkov/libpassqlite/wiki/Raw-bindings#run-query)

*More details read on* [wiki page](https://github.com/isemenkov/libpassqlite/wiki/Raw-bindings).



### Object wrapper

[sqlite3.database.pas](https://github.com/isemenkov/libpassqlite/blob/master/source/sqlite3.database.pas) file contains the SQLite object wrapper.

* [Create database](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Database#create-database)
* [Run query](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Database#run-query)

Objects returned by the wrapper are owned by the object that created them: queries by the database, results by the query, row iterators by the result and rows by the iterator. They are freed together with their owner, so they don't need to be freed by hand, but they can be freed earlier to release memory, for example a query created in a loop. `TSQLite3Query.Run` returns the same result object on every call, a row object is reused for every row and its blob buffers are valid until the iterator moves to the next row. Bind values to a query after `Reset`, SQLite rejects bindings of a running statement. Strings are passed to SQLite as UTF-8.

*More details read on* [wiki page](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Database).



### Query builder

[sqlite3.builder.pas](https://github.com/isemenkov/libpassqlite/blob/master/source/sqlite3.builder.pas) file contains the SQLite query builder.

* [Create database](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Builder#create-database)
* [Raw query](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Builder#raw-query)
* [Table](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Builder#table)
  * [Schema](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Schema)
  * [Select](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Select)
  * [Insert](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Insert)
  * [Update](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Update)
  * [Delete](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Delete)
* [Transaction](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Builder#transaction)

`Table` returns the same table object for the same name. Tables are owned by the builder, select, insert, update and delete builders are owned by their table. Free a statement builder after `Get` when it is created in a long loop, otherwise it is kept until the builder is freed.

*More details read on* [wiki page](https://github.com/isemenkov/libpassqlite/wiki/TSQLite3Builder).