from pathlib import Path
import sys


CLI_GUARD = """#ifdef OVERRIDE_PATH_ENABLED
#undef OVERRIDE_PATH_ENABLED
#endif

"""
CLI_SOURCES = ("main/main.cpp", "core/config/project_settings.cpp")


def update(root, enabled):
    for relative in CLI_SOURCES:
        path = root / relative
        source = path.read_text(encoding="utf-8")
        available = CLI_GUARD not in source
        if enabled == available:
            continue
        if enabled:
            source = source.replace(CLI_GUARD, "", 1)
        else:
            index = source.index("#include ")
            source = source[:index] + CLI_GUARD + source[index:]
        path.write_text(source, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    update(Path(sys.argv[1]).resolve(), sys.argv[2] == "test")
