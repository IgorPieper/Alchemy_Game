import arcade
import json
import os
import time
from datetime import datetime
from pyglet.math import Vec2

from logic.elements import Element, ELEMENTS_PATH
from styles.main_styles import *
from styles.preferences import *
from utils.paths import resource_path, USER_DATA
from utils.asset_manager import AssetManager


class Alchemy(arcade.Window):

    def __init__(self):
        super().__init__(SCREEN_WIDTH, SCREEN_HEIGHT, SCREEN_TITLE, fullscreen=fullscreen, visible=os.environ.get("ALCHEMY_TESTING") != "1")
        arcade.set_background_color(arcade.color.ASH_GREY)
        self.camera = arcade.Camera(self.width, self.height)
        self.clear_log()
        self.elements = []
        self.unlocked_elements = []
        self.history = []
        self.dragging_element = None
        self.click_count = 0
        self.last_click_time = 0
        self.last_click_position = None
        self.click_threshold = 0.25
        self.current_screen_view = 0
        self.button_placement = 1
        self.every_element_count = len([p for p in ELEMENTS_PATH.glob("*.png")])
        self.catalog_scroll = 0
        self.elements_count = ""
        self.spawn_default_elements(SCREEN_MIDDLE_WIDTH, SCREEN_MIDDLE_HEIGHT, ELEMENTS_SPACING)
        self.update_progress_text()
        self.combinations_data = self.load_combinations_data(resource_path("data/combinations.json"))
        if debugging_mode:
            self.debugging_unlock_all()
        self.load_progress()

    @staticmethod
    def load_combinations_data(path):
        with open(path, "r", encoding="utf-8") as file:
            return json.load(file)

    def update_progress_text(self):
        self.elements_count = f"Progress: {len(self.unlocked_elements)}/{self.every_element_count}"

    def on_draw(self):
        arcade.start_render()
        arcade.draw_lrwh_rectangle_textured(0, 0, self.width, self.height, BACKGROUND_IMAGE)
        if self.current_screen_view == 1:
            self.draw_catalog()
            return
        arcade.draw_texture_rectangle(SETTING_BUTTON_X, SETTING_BUTTON_Y, SETTING_ICON.width, SETTING_ICON.height, SETTING_ICON)
        for element in self.elements:
            element.draw()
        arcade.draw_rectangle_filled(RIGHT_PANEL_MIDDLE_WIDTH, RIGHT_PANEL_MIDDLE_HEIGHT, RIGHT_PANEL_WIDTH, RIGHT_PANEL_HEIGHT, TRANSPARENT_BLACK)
        arcade.draw_text(self.elements_count, RIGHT_PANEL_MIDDLE_WIDTH, RIGHT_PANEL_MIDDLE_HEIGHT - 37, arcade.color.WHITE, 18, anchor_x="center")
        arcade.draw_text("------------------------", RIGHT_PANEL_MIDDLE_WIDTH, RIGHT_PANEL_MIDDLE_HEIGHT - 54, arcade.color.WHITE, 18, anchor_x="center")
        self.draw_button(1, ALL_ELEMENTS_ICON, "Catalog")
        self.draw_button(0, RECYCLE_ICON, "Clear")

    def draw_button(self, modifier, icon, text):
        padding_height = PADDING_HEIGHT + 80 * modifier
        arcade.draw_texture_rectangle(PADDING_WIDTH, padding_height, icon.width, icon.height, icon)
        arcade.draw_text(text, PADDING_WIDTH + 40, padding_height - 8, arcade.color.WHITE, 20, anchor_x="left")

    def catalog_entries(self):
        columns = max(1, (self.width - 100) // 120)
        rows = max(1, (self.height - 160) // 120)
        maximum = max(0, (len(self.unlocked_elements) + columns - 1) // columns - rows)
        self.catalog_scroll = min(maximum, max(0, self.catalog_scroll))
        start = self.catalog_scroll * columns
        for index, name in enumerate(self.unlocked_elements[start:start + columns * rows]):
            yield name, 70 + index % columns * 120, self.height - 80 - index // columns * 120

    def draw_catalog(self):
        arcade.draw_texture_rectangle(BACK_BUTTON_X, BACK_BUTTON_Y, BACK_BUTTON.width, BACK_BUTTON.height, BACK_BUTTON)
        for name, x, y in self.catalog_entries():
            texture = AssetManager.get_element(name)
            arcade.draw_texture_rectangle(x, y, texture.width, texture.height, texture)
            arcade.draw_text(Element.translation(name), x, y - 65, arcade.color.WHITE, 13, width=112, align="center", multiline=True, anchor_y="top", anchor_x="center")

    def on_mouse_scroll(self, x, y, scroll_x, scroll_y):
        if self.current_screen_view == 1:
            self.catalog_scroll = max(0, self.catalog_scroll - int(scroll_y))

    def on_key_press(self, symbol, modifiers):
        if symbol == arcade.key.ESCAPE:
            if self.current_screen_view == 1:
                self.current_screen_view = 0
            else:
                self.close()

    def update(self, delta_time):
        pass

    def on_mouse_press(self, x, y, button, modifiers):
        if button != arcade.MOUSE_BUTTON_LEFT:
            return
        if self.current_screen_view == 1:
            if (x - BACK_BUTTON_X) ** 2 + (y - BACK_BUTTON_Y) ** 2 < BACK_BUTTON_RADIUS ** 2:
                self.current_screen_view = 0
                return
            for name, cx, cy in self.catalog_entries():
                if abs(x - cx) <= 55 and abs(y - cy) <= 55:
                    self.current_screen_view = 0
                    self.add_element(name, min(x, RIGHT_PANEL_LEFT_BORDER - 60), y)
                    self.dragging_element = self.elements[-1]
                    self.dragging_element.dragging = True
                    return
            return
        current_time = time.monotonic()
        if button == arcade.MOUSE_BUTTON_LEFT:
            if current_time - self.last_click_time < self.click_threshold and self.last_click_position is not None and (x - self.last_click_position[0]) ** 2 + (y - self.last_click_position[1]) ** 2 < 400:
                self.click_count += 1
            else:
                self.click_count = 1
            self.last_click_time = current_time
            self.last_click_position = (x, y)

        element_clicked, element = self.handle_element_mouse_press(x, y)

        if self.click_count == 3:
            self.handle_triple_click(x, y, element_clicked, element)
            self.click_count = 0
            return

        if self.click_count == 2:
            if (x - SETTING_BUTTON_X) ** 2 + (y - SETTING_BUTTON_Y) ** 2 < SETTING_BUTTON_RADIUS ** 2:
                self.log_action("The game has been turned off")
                self.close()

        if self.current_screen_view == 0:
            self.handle_panel_click(x, y)

        if self.current_screen_view == 1:
            if (x - BACK_BUTTON_X) ** 2 + (y - BACK_BUTTON_Y) ** 2 < BACK_BUTTON_RADIUS ** 2:
                self.current_screen_view = 0


    def handle_element_mouse_press(self, x, y):
        for element in reversed(self.elements):
            if element.check_mouse_press(x, y):
                self.elements.remove(element)
                self.elements.append(element)
                self.dragging_element = element
                self.log_action(f"Moving {element.name}")
                return True, element
        return False, None

    def handle_triple_click(self, x, y, clicked, element):
        if clicked:
            clone = Element(element.name, element.position_x + 75, element.position_y + 75)
            self.elements.append(clone)
        else:
            self.spawn_default_elements(x, y, ELEMENTS_SPACING)

    def handle_panel_click(self, x, y):
        if BUTTON_LEFT_WALL < x < BUTTON_RIGHT_WALL and CLEAR_BUTTON_BOTTOM_WALL < y < CLEAR_BUTTON_TOP_WALL:
            self.log_action(f"The user deleted {len(self.elements)} elements")
            self.elements.clear()
            self.dragging_element = None

        if BUTTON_LEFT_WALL < x < BUTTON_RIGHT_WALL and ELEMENT_BUTTON_BOTTOM_WALL < y < ELEMENT_BUTTON_TOP_WALL:
            self.current_screen_view = 1
            self.dragging_element = None

    def on_mouse_release(self, x, y, button, modifiers):
        if button != arcade.MOUSE_BUTTON_LEFT:
            return
        held = self.dragging_element
        if held is not None and held in self.elements:
            if x >= RIGHT_PANEL_LEFT_BORDER:
                self.elements.remove(held)
            else:
                self.handle_drop_collision()
            held.check_mouse_release()
        self.dragging_element = None

    def handle_drop_collision(self):
        for element in self.elements:
            if element != self.dragging_element and self.dragging_element.collides_with(element):
                result = self.combine_elements(self.dragging_element, element)
                if result:
                    x = (self.dragging_element.center_x + element.center_x) / 2
                    y = (self.dragging_element.center_y + element.center_y) / 2
                    if isinstance(result, list):
                        for name in result:
                            self.add_element(name, x, y)
                            x += 80
                            y += 80
                    else:
                        self.add_element(result, x, y)
                    self.log_action(f"Used {element.name}")
                    self.log_action(f"Used {self.dragging_element.name}")
                    self.elements.remove(self.dragging_element)
                    self.elements.remove(element)
                    break

    def on_mouse_drag(self, x, y, dx, dy, buttons, modifiers):
        if self.dragging_element and buttons & arcade.MOUSE_BUTTON_LEFT:
            self.dragging_element.center_x = max(50, min(self.width - 50, x))
            self.dragging_element.center_y = max(50, min(self.height - 50, y))

    def add_element(self, name, x, y):
        self.elements.append(Element(name, x, y))
        if name not in self.unlocked_elements:
            self.unlocked_elements.append(name)
        self.unlocked_elements.sort()
        self.update_progress_text()
        self.log_action(f"{name} has been made")
        self.save_progress()

    def spawn_default_elements(self, x, y, spacing):
        positions = {
            "north": (x, y + spacing // 2),
            "east": (x + spacing // 2, y),
            "west": (x - spacing // 2, y),
            "south": (x, y - spacing // 2)
        }
        names = ["water", "fire", "dirt", "wind"]
        keys = ["east", "west", "south", "north"]
        for name, key in zip(names, keys):
            self.elements.append(Element(name, *positions[key]))
            if name not in self.unlocked_elements:
                self.unlocked_elements.append(name)
        self.log_action("Water, Fire, Dirt and Wind have been unlocked")
        self.update_progress_text()

    def combine_elements(self, e1, e2):
        for combo in self.combinations_data:
            if {combo["element1"], combo["element2"]} == {e1.name, e2.name}:
                result = combo["result"]
                if isinstance(result, list):
                    for r in result:
                        if r not in self.unlocked_elements:
                            self.unlocked_elements.append(r)
                            self.log_action(f"{r} has been unlocked")
                else:
                    if result not in self.unlocked_elements:
                        self.unlocked_elements.append(result)
                        self.log_action(f"{result} has been unlocked")
                self.unlocked_elements.sort()
                self.update_progress_text()
                self.save_progress()
                return result
        return None

    def clear_log(self):
        USER_DATA.mkdir(parents=True, exist_ok=True)
        with open(LOG, "w", encoding="utf-8"):
            pass
        self.log_action("The game has been launched")

    def log_action(self, message):
        current_time = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        with open(LOG, "a", encoding="utf-8") as f:
            f.write(f"{current_time} | {message}\n")

    def debugging_unlock_all(self):
        for file in os.listdir(ELEMENTS_PATH):
            if os.path.isfile(os.path.join(ELEMENTS_PATH, file)):
                name = os.path.splitext(file)[0]
                if name not in self.unlocked_elements:
                    self.unlocked_elements.append(name)

    def load_progress(self):
        try:
            data = json.loads((USER_DATA / "progress.json").read_text(encoding="utf-8"))
            if isinstance(data, dict) and isinstance(data.get("unlocked"), list):
                for name in data["unlocked"]:
                    if isinstance(name, str) and (ELEMENTS_PATH / (name + ".png")).is_file() and name not in self.unlocked_elements:
                        self.unlocked_elements.append(name)
        except (OSError, ValueError):
            pass
        self.unlocked_elements.sort()
        self.update_progress_text()

    def save_progress(self):
        USER_DATA.mkdir(parents=True, exist_ok=True)
        temporary = USER_DATA / "progress.tmp"
        temporary.write_text(json.dumps({"version": "2.0", "unlocked": self.unlocked_elements}), encoding="utf-8")
        temporary.replace(USER_DATA / "progress.json")
