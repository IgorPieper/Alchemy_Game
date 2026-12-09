"""Alchemy 2.0 — Python edition."""
import os
import sys

if "--smoke-test" in sys.argv:
    os.environ["ALCHEMY_TESTING"] = "1"

from logic.alchemy import Alchemy
import arcade


def main():
    game = Alchemy()
    if "--smoke-test" in sys.argv:
        assert len(game.combinations_data) == 72
        game.on_draw()
        game.ctx.finish()
        game.close()
        return
    arcade.run()


if __name__ == "__main__":
    main()
