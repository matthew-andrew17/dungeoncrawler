"""Builds the campaign's composed maps into game/data/campaign (see compose.py).

    python3 maps/build_maps.py            every map
    python3 maps/build_maps.py lowfield   just the ones named
"""
import sys

import act1
import act2
import act3

if __name__ == "__main__":
    wanted = sys.argv[1:]
    for make in act1.MAPS + act2.MAPS + act3.MAPS:
        if not wanted or make.__name__ in wanted:
            make()
