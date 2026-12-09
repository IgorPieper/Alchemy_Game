import sys,os,json,tempfile,hashlib,uuid
from pathlib import Path
base=Path(__file__).resolve().parents[1];sys.path.insert(0,str(base));os.environ['ALCHEMY_TESTING']='1';os.environ['ALCHEMY_USER_DATA']=tempfile.mkdtemp(prefix='alchemy2-test-')
import arcade
from logic.alchemy import Alchemy
from logic.elements import Element
w=Alchemy()
assert len(w.elements)==4 and len(w.unlocked_elements)==4,'Only four starters should be unlocked'
assert len(w.combinations_data)==72
for r in w.combinations_data:
 a=Element(r['element1']);b=Element(r['element2']);expected=r['result']
 assert w.combine_elements(a,b)==expected,(a.name,b.name)
 assert w.combine_elements(b,a)==expected
w.elements.clear();w.add_element('water',150,250);w.add_element('dirt',350,250)
w.on_mouse_press(150,250,arcade.MOUSE_BUTTON_LEFT,0);held=w.dragging_element
assert held and held.name=='water'
w.on_mouse_drag(350,250,200,0,arcade.MOUSE_BUTTON_LEFT,0)
w.on_mouse_release(350,250,arcade.MOUSE_BUTTON_LEFT,0)
assert [e.name for e in w.elements]==['mud'] and not held.dragging and w.dragging_element is None
w.on_mouse_press(w.elements[0].center_x,w.elements[0].center_y,arcade.MOUSE_BUTTON_LEFT,0)
w.on_mouse_drag(w.width-20,250,300,0,arcade.MOUSE_BUTTON_LEFT,0)
w.on_mouse_release(w.width-20,250,arcade.MOUSE_BUTTON_LEFT,0)
assert not w.elements
w.current_screen_view=1
entries=list(w.catalog_entries());name,x,y=entries[0];w.on_mouse_press(x,y,arcade.MOUSE_BUTTON_LEFT,0)
assert w.current_screen_view==0 and w.dragging_element and w.dragging_element.name==name
w.on_mouse_release(x,y,arcade.MOUSE_BUTTON_LEFT,0)
w.current_screen_view=1;w.on_mouse_scroll(0,0,0,-100);entries=list(w.catalog_entries());assert entries and w.catalog_scroll>0
w.on_draw();w.ctx.finish();arcade.get_image(0,0,w.width,w.height).save(str(Path(os.environ["ALCHEMY_USER_DATA"])/"catalog.png"))
w.current_screen_view=0;w.on_draw();w.ctx.finish();arcade.get_image(0,0,w.width,w.height).save(str(Path(os.environ["ALCHEMY_USER_DATA"])/"board.png"))
assert Path(os.environ['ALCHEMY_USER_DATA'],'progress.json').is_file()
assert hashlib.sha256((base/'data/combinations.json').read_bytes()).hexdigest()=='8e0b683ab564a8713ac380573c5fef26cd8452e16ac803c6e186b93e4b78b1ba'
w.close()
w=Alchemy();assert len(w.unlocked_elements)>4;w.close()
print('PYTHON 2.0: PASS — 72 recipes both ways, four starters, drag-and-drop, deletion, catalog pickup/scroll, render, save/reload and unchanged recipe data')
