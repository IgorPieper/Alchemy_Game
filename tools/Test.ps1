$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
$originalAppData = $env:APPDATA
try {
    $env:APPDATA = Join-Path (Get-Location) '.tools/test-data'
    New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
    $engine = '.tools/godot/Godot_v4.7.2-stable_win64_console.exe'
    $prepared = & $engine --headless --path . --script tools/prepare_art.gd 2>&1
    if ($LASTEXITCODE -ne 0 -or ($prepared -match 'ERROR:')) { $prepared; throw 'Artwork preparation failed' }
    foreach ($test in @('tests/test_game.gd', 'tests/test_ui.gd', 'tests/test_settings.gd', 'tests/test_categories.gd', 'tests/test_content_editor.gd', 'tests/test_recipe_deletion.gd', 'tests/test_recipe_editing.gd', 'tests/test_shared_content.gd', 'tests/test_element_art.gd', 'tests/test_direct_drag.gd', 'tests/test_visual_content.gd', 'tests/test_item_form.gd', 'tests/test_achievements_hints.gd', 'tests/test_category_overrides.gd', 'tests/test_preferences_transfer.gd', 'tests/test_board_feedback.gd', 'tests/test_recipe_exclusions.gd', 'tests/test_recipe_search_picker.gd', 'tests/test_highlight_drag.gd', 'tests/test_category_propagation.gd', 'tests/test_snowman_links.gd', 'tests/test_collection_completion.gd', 'tests/test_used_recipes.gd', 'tests/test_recipe_pagination.gd', 'tests/test_challenges.gd', 'tests/test_first_night.gd', 'tests/test_solar_system.gd', 'tests/test_completed_unlock_flow.gd', 'tests/test_progress_rewards_export.gd', 'tests/test_recipe_requirements.gd', 'tests/test_challenge_editor.gd', 'tests/test_cards_focus_hints.gd', 'tests/test_reaction_speed_blind.gd')) {
        $output = & $engine --headless --path . --script $test 2>&1
        $code = $LASTEXITCODE
        $output | Write-Output
        if ($code -ne 0 -or ($output -match 'ERROR:|TESTS: FAIL')) { throw "Test failed: $test" }
    }
    python tools/verify_data.py
    if ($LASTEXITCODE -ne 0) { throw 'Original data verification failed' }
} finally {
    $env:APPDATA = $originalAppData
    Pop-Location
}
