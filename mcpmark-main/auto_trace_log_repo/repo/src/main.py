import argparse


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="auto_trace_log_repo")
    sub = parser.add_subparsers(dest="cmd", required=True)

    greet = sub.add_parser("greet", help="Print a greeting")
    greet.add_argument("--name", required=True)

    calc = sub.add_parser("calc", help="Add two integers")
    calc.add_argument("--a", type=int, required=True)
    calc.add_argument("--b", type=int, required=True)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.cmd == "greet":
        print(f"Hello, {args.name}!")
        return 0

    if args.cmd == "calc":
        print(args.a + args.b)
        return 0

    # Should be unreachable due to required=True
    return 2


if __name__ == "__main__":
    raise SystemExit(main())


