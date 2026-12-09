import arcade
from utils.paths import resource_path


class AssetManager:
    element_textures = {}
    icons = {}

    @staticmethod
    def get_element(name):
        if name not in AssetManager.element_textures:
            try:
                AssetManager.element_textures[name] = arcade.load_texture(str(resource_path(f"art/elements/{name}.png")))
            except FileNotFoundError:
                AssetManager.element_textures[name] = arcade.load_texture(str(resource_path("art/functional/element_not_found.png")))
        return AssetManager.element_textures[name]

    @staticmethod
    def get_icon(path):
        if path not in AssetManager.icons:
            AssetManager.icons[path] = arcade.load_texture(str(resource_path(path)))
        return AssetManager.icons[path]
