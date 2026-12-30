<?php
// Writes LastWatch-Guild/DungeonLoot.lua from the website's list of what drops where, so the two never disagree.
//   php tools/loot.php ../lastwatch-site/app/loot.php > LastWatch-Guild/DungeonLoot.lua
echo "-- Last Watch: what drops in every dungeon. Made by tools/loot.php from the website's list (app/loot.php). Don't edit it by hand.\n";
echo "-- { name, from level, to level, { item numbers } }. Names and stats come from the game.\nlocal _, ns = ...\nns.DungeonLoot = {\n";
foreach (require $argv[1] as [$n, $lo, $hi, $bosses]) {
  $ids = array_values(array_unique(array_merge(...array_values($bosses)))); sort($ids);
  echo '  { "' . addcslashes($n, '"\\') . "\", $lo, $hi, { " . implode(', ', $ids) . " } },\n";
}
echo "}\n";
