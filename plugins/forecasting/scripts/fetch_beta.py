# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["yfinance==1.2.0"]
# ///
"""Fetch a student's USD equity, market proxy and bill rate. R computes all returns and fits."""
import argparse
import csv
from datetime import date, datetime, timedelta, timezone
from http.client import HTTPException
import hashlib
import io
import json
import math
from pathlib import Path
import sys
import tempfile
import warnings
from urllib.request import Request, urlopen

MARKET = "SPY"
MONTHS = 60
FRED = "https://fred.stlouisfed.org/graph/fredgraph.csv?id=TB4WK"
# H.15 publishes FRED's TB4WK as RIFSGFSW04_N.M (monthly discount rate, percent per year).
H15 = ("https://www.federalreserve.gov/datadownload/Output.aspx?rel=H15"
       "&series=d7e27b7b09a3a7feae95b9c61781fcd8&lastobs=&from=&to="
       "&filetype=csv&label=include&layout=seriescolumn&type=package")


def bill_rates(months, archive):
    dates = [m.isoformat() for m in months]
    reference = None
    if archive:
        with archive.open() as f:
            rows = list(csv.DictReader(f))
        if [r["month"] for r in rows] != dates:
            raise ValueError("The course bill months differ from this window.")
        reference = [float(r["tb4wk_annual_pct"]) for r in rows]

    for source in (H15, FRED):
        try:
            request = Request(source, headers={"User-Agent": "Decision614/1.0", "Accept": "text/csv"})
            with urlopen(request, timeout=10) as response:
                raw = response.read()
            lines = io.StringIO(raw.decode("utf-8-sig"))
            if source == H15:
                for _ in range(5):
                    next(lines)
                rates = {r["Time Period"] + "-01": r["RIFSGFSW04_N.M"] for r in csv.DictReader(lines)}
            else:
                rates = {r["observation_date"]: r["TB4WK"] for r in csv.DictReader(lines)}
            values = [float(rates[d]) for d in dates]
            if all(map(math.isfinite, values)) and (reference is None or values == reference):
                return values, source, raw
        except (OSError, HTTPException, ValueError, TypeError, KeyError, StopIteration, csv.Error):
            continue
    if reference is None:
        raise ValueError("No complete Fed H.15 or FRED bill history available. Retry the acquisition.")
    return reference, "Verified course TB4WK archive (public feeds unavailable or revised)", archive.read_bytes()


def month_offset(first, distance):
    year, index = divmod(first.year * 12 + first.month - 1 + distance, 12)
    return date(year, index + 1, 1)


def write_csv(path, fields, rows):
    with path.open("w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(fields)
        writer.writerows(rows)


def comparison(yf, args):
    receipt = json.loads((args.out / "request.json").read_text())
    if receipt["stock"] != args.stock or receipt["as_of"] != args.as_of.isoformat() or receipt["market"] != MARKET:
        raise ValueError("Reopen the completed acquisition for your chosen company.")
    stock = yf.Ticker(args.stock)
    now = datetime.now(timezone.utc)
    result = {"stock": args.stock, "market": MARKET, "retrieved_utc": now.isoformat()}
    try:
        info = stock.get_info()
        if info["symbol"] == args.stock and info["currency"] == "USD" and math.isfinite(info["beta"]):
            result["beta"] = info["beta"]
    except Exception:
        result["beta"] = None

    def closes(ticker):
        frame = ticker.history(period="1mo", interval="1d", auto_adjust=True, timeout=10)
        meta = ticker.history_metadata
        if meta["currency"] != "USD" or frame.index.has_duplicates:
            raise ValueError("Unusable daily prices.")
        # Include today's bar only after the exchange's reported close and a delay.
        end = datetime.fromtimestamp(meta["currentTradingPeriod"]["regular"]["end"], frame.index.tz)
        today = now.astimezone(frame.index.tz).date()
        closed = end.date() == today and now >= end + timedelta(minutes=20)
        return {ts.date(): price for ts, price in frame.Close.items()
                if (ts.date() < today or (ts.date() == today and closed)) and math.isfinite(price) and price > 0}

    try:
        a, b = closes(stock), closes(yf.Ticker(MARKET))
        days = sorted(a)[-2:]
        if (len(days) == 2 and days == sorted(b)[-2:] and days[-1].isoformat() >= receipt["end_exclusive"]
                and now.date() - days[-1] <= timedelta(days=7)):
            result["prices"] = [{"date": d.isoformat(), "stock": a[d], "market": b[d]} for d in days]
    except Exception:
        result["prices"] = None
    print(json.dumps(result))


def fetch(args, stage):
    import yfinance as yf
    warnings.filterwarnings("ignore", category=DeprecationWarning, module=r"yfinance\.utils")
    if yf.__version__ != "1.2.0":
        raise ValueError("Run fetch-beta.R to use the course version of yfinance.")
    stocks = json.loads(Path(__file__).with_name("stocks.json").read_text())
    if args.stock not in stocks:
        raise ValueError("Use a listed Magnificent Seven stock, SPY and 60 return months.")
    manifest = Path("manifest.json")
    if manifest.exists():
        kit = json.loads(manifest.read_text())
        if kit.get("stock") != args.stock or kit["release_date"] != args.as_of.isoformat():
            raise ValueError("Use the symbol and cutoff in the beta activity.")
    yf.set_tz_cache_location(str(stage / ".vendor-cache"))
    if args.compare:
        return comparison(yf, args)
    raw = stage / "source"
    raw.mkdir()
    current_month = args.as_of.replace(day=1)
    end = month_offset(current_month, -1)
    start, stop = month_offset(end, -MONTHS), month_offset(end, 1)
    months = [month_offset(start, n) for n in range(MONTHS + 1)]
    # Retrospective proxy only. The prior monthly discount-rate average can be published later.
    rates, rate_access, original = bill_rates(months[:-1], args.verified_bills)
    (raw / "TB4WK.csv").write_bytes(original)
    write_csv(stage / "tb4wk.csv", ["month", "tb4wk_annual_pct"], zip(months[:-1], rates))
    print(f"Bill rates {months[0]} through {months[-2]}: {rate_access}")

    prices = []
    month_ends = {}
    assets = {}
    for role, symbol in (("stock", args.stock), ("market", MARKET)):
        instrument = yf.Ticker(symbol)
        frame = instrument.history(start=start.isoformat(), end=stop.isoformat(), interval="1d",
                                   auto_adjust=True, actions=True)
        if frame.empty:
            raise ValueError(f"No daily history returned for {symbol}. Verify the ticker/window or retry.")
        meta = instrument.history_metadata
        if meta.get("currency") != "USD":
            raise ValueError(f"Verify {symbol}'s currency: the provider returned {meta.get('currency')!r}; this exercise uses USD.")
        if frame.index.has_duplicates:
            raise ValueError(f"Duplicate trading dates for {symbol}.")
        frame.to_csv(raw / (role + ".csv"))
        ends = {}
        for ts, close in frame["Close"].sort_index().items():
            d = ts.date()
            if math.isfinite(close) and close > 0 and start <= d < stop:
                ends[d.replace(day=1)] = d
                prices.append((d.isoformat(), symbol, close))
        missing = [m.isoformat() for m in months if m not in ends]
        if missing:
            raise ValueError(f"Missing price months for {symbol}, starting {missing[0]}. Retry the download or follow the Canvas instructions for a blocked feed.")
        month_ends[symbol] = ends
        assets[symbol] = {"currency": meta["currency"], "exchange": meta.get("exchangeName"),
                          "first_daily_date": frame.index[0].date().isoformat(),
                          "last_daily_date": frame.index[-1].date().isoformat(), "daily_rows": len(frame)}
    for month in months:
        stock_date = month_ends[args.stock][month]
        market_date = month_ends[MARKET][month]
        if stock_date != market_date or (month_offset(month, 1) - market_date).days > 7:
            raise ValueError(f"Stale or unmatched final trading dates for {month:%Y-%m}: {stock_date}, {market_date}.")
    write_csv(stage / "prices.csv", ["date", "symbol", "adjusted_close"], sorted(prices))
    return {"as_of": args.as_of.isoformat(), "retrieved_utc": datetime.now(timezone.utc).isoformat(),
            "stock": args.stock, "market": MARKET, "currency": "USD", "assets": assets,
            # Keep the series identifier stable across publication channels.
            "price_source": "Yahoo Finance via yfinance 1.2.0", "rate_source": FRED, "rate_access": rate_access,
            "source_mode": "latest vintage", "interval": "1d", "price_field": "Close",
            "auto_adjust": True, "actions": True, "start_inclusive": start.isoformat(),
            "end_exclusive": stop.isoformat(), "return_months": MONTHS,
            "rate_months": "anchor month through the month before the last return month", "daily_rows": len(prices),
            "file_sha256": {p.relative_to(stage).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
                            for p in sorted(stage.rglob("*.csv"))}}


def check_environment():
    import importlib
    import importlib.metadata
    import tomllib

    aliases = {"beautifulsoup4": "bs4", "python-dateutil": "dateutil", "protobuf": "google.protobuf"}
    packages = tomllib.loads(Path(__file__).with_suffix(".py.lock").read_text())["package"]
    for pkg in packages:
        name = pkg["name"]
        if importlib.metadata.version(name) != pkg["version"]:
            raise SystemExit(f"Unexpected version of {name}")
        importlib.import_module(aliases.get(name, name.replace("-", "_")))
    print(f"Python {sys.version.split()[0]} and {len(packages)} stock packages verified")


def main():
    if sys.argv[1:] == ["--check"]:
        return check_environment()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stock", required=True, type=str.upper)
    parser.add_argument("--as-of", type=date.fromisoformat, required=True)
    parser.add_argument("--out", type=Path, required=True, help="Dedicated local acquisition folder")
    parser.add_argument("--compare", action="store_true", help="Check latest market data after the dated fit")
    parser.add_argument("--verified-bills", type=Path, help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.compare:
        with tempfile.TemporaryDirectory() as tmp:
            return fetch(args, Path(tmp))
    args.out.mkdir(parents=True, exist_ok=True)
    receipt = args.out / "request.json"
    fail = args.out / "fetch-failure.json"
    if receipt.exists():
        parser.error("A completed acquisition already exists. Check its receipt and reuse it.")
    try:
        with tempfile.TemporaryDirectory(dir=args.out, prefix=".fetch-") as tmp:
            stage = Path(tmp)
            outcome = fetch(args, stage)
            for rel in outcome["file_sha256"]:
                dest = args.out / rel
                dest.parent.mkdir(parents=True, exist_ok=True)
                (stage / rel).replace(dest)
            (stage / "request.json").write_text(json.dumps(outcome, indent=2) + "\n", encoding="utf-8")
            (stage / "request.json").replace(receipt)
        fail.unlink(missing_ok=True)
    except Exception as error:
        failure = {"stock": args.stock, "market": MARKET, "as_of": args.as_of.isoformat(),
                   "months": MONTHS,
                   "attempted_utc": datetime.now(timezone.utc).isoformat(), "error": str(error)}
        with (args.out / "attempts.jsonl").open("a", encoding="utf-8") as log:
            log.write(json.dumps(failure) + "\n")
        fail.write_text(json.dumps(failure, indent=2) + "\n", encoding="utf-8")
        parser.exit(1, f"Acquisition failed. See {fail}. {error}\n")
    print(f"{outcome['return_months']} completed return months plus one price anchor. Receipt: {receipt}")


if __name__ == "__main__":
    main()
