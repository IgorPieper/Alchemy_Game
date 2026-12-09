"""Check current data against retained provenance hashes, without legacy copies."""
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
baseline = json.loads((root / 'artwork/original-baseline.json').read_text(encoding='utf-8'))
assert hashlib.sha256((root / 'data/combinations.json').read_bytes()).hexdigest() == baseline['recipes_sha256'], 'Original recipes changed'
elements = json.loads((root / 'data/elements.json').read_text(encoding='utf-8'))
assert len(elements) == 53
manifest = root / 'artwork/element-overrides.json'
overrides = json.loads(manifest.read_text(encoding='utf-8')) if manifest.exists() else {}
for entry in elements:
    current = root / entry['texture']
    actual = hashlib.sha256(current.read_bytes()).hexdigest()
    expected = overrides.get(entry['id'], {}).get('sha256', baseline['graphics'][entry['id']])
    assert actual == expected, f'Unexpected graphic change: {current.name}'
ids = {entry['id'] for entry in elements}
categories = json.loads((root / 'data/categories.json').read_text(encoding='utf-8'))
category_ids = {entry['id'] for entry in categories}
assert len(category_ids) == len(categories), 'Duplicate category identifiers'
for category in categories:
    assert category['members'] and len(set(category['members'])) == len(category['members'])
    assert set(category['members']) <= ids and category['icon'] in ids
    assert category['name'] and category['name_en']
rules = json.loads((root / 'data/category_recipes.json').read_text(encoding='utf-8'))
for recipe in rules:
    for key in ['element1', 'element2']:
        ingredient = recipe[key]
        assert ingredient[9:] in category_ids if ingredient.startswith('category:') else ingredient in ids
    output = recipe['result'] if isinstance(recipe['result'], list) else [recipe['result']]
    assert set(output) <= ids
print(f'MIGRATION: PASS — 72 original recipes; {53 - len(overrides)} original graphics, {len(overrides)} approved replacements; provenance verified without legacy game files')
