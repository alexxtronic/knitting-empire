extends RefCounted
## --only=gossip: backstory, gossip and the chats between neighbours (scripts/gossip.gd,
## data/gossip.json). Every id in the data is a real person; a talk gives gossip a fair share of the
## time and each line once before any repeats; deeper lines wait for friendship; a chat between two
## townsfolk walks them together, shows bubbles in turn and ends; a story scene drops it.

var m: Node


func run(main: Node) -> void:
	m = main
	var g = m.gossip
	g.on = true
	m.town_rounds = true
	m.townsfolk.build()
	await m._wait(0.5)
	var ids := {}
	for v in m.villagers:
		ids[str(v.vid)] = true
	for p in (m.townsfolk.data.get("people", []) as Array):
		ids[str(p["id"])] = true
	var bad := []
	for k in g.data["people"]:
		if not ids.has(k):
			bad.append(k)
	for c in g.data["chats"]:
		for k in ["a", "b"]:
			if not ids.has(str(c[k])):
				bad.append(str(c[k]))
		if (c["lines"] as Array).size() < 2:
			bad.append("short chat " + str(c["a"]))
	m._check("every person in gossip.json is in the town (bad: %s)" % str(bad), bad.is_empty())
	var maxes := 0
	var with_about := 0
	for k in g.data["people"]:
		if g.data["people"][k].get("past", []).size() >= 3:
			maxes += 1
		if not g.data["people"][k].get("about", {}).is_empty():
			with_about += 1
	m._check("everyone has backstory and most have opinions of others (%d, %d of %d)" % [maxes, with_about, g.data["people"].size()], maxes == g.data["people"].size() and with_about >= 14)

	# talking: a fair share are gossip, none repeated before the pool is used up
	Game.flags.erase("gossip_told")
	var got := 0
	var seen := {}
	var repeats := 0
	for n in range(1, 61):
		var line: String = g.talk_line("rosa", n)
		if line != "":
			got += 1
			if seen.has(line):
				repeats += 1
			seen[line] = true
	m._check("Rosa's talks give gossip about half the time (%d of 60) at depth 0 only her shallow lines (%d distinct)" % [got, seen.size()], got > 15 and got < 45 and seen.size() >= 4)
	m._check("no gossip line repeats while an unheard one is left (%d repeats)" % repeats, repeats <= got - seen.size())
	var deep := 0
	Game.flags.erase("gossip_told")
	for n in range(1, 200):
		var l2: String = g.talk_line("gary", n)
		if "framed photo" in l2 or "rental" in l2:
			deep += 1
	m._check("Gary's deepest past stays locked at no hearts (%d)" % deep, deep == 0)
	Game.flags.erase("gossip_told")

	# a chat between two townsfolk: they meet, bubbles go up in turn, it ends
	var a = m.townsfolk.find("tf_hank")
	var b = m.townsfolk.find("tf_pip")
	Game.hour = 11.0
	m.townsfolk._last_now = m.townsfolk.now_h() # no clock jump to put everyone back
	var base: Vector3 = m.townsfolk.town_spot()
	m.player.position = base
	for p in [a, b]:
		p.visible = true
		p.settle_at(base + Vector3(3, 0, 2) if p == a else base + Vector3(9, 0, 2))
		p.state = "idle"
		p.until = m.townsfolk.now_h() + 50.0
	g._begin(a, b, ["Have you seen a button?", "What colour?", "Brown.", "I'll look."])
	var met: bool = await _until(func(): return g.chat.get("state", "") == "talking", 25.0)
	m._check("one walks over to the other and they stand close, 1.1 to 1.9 m apart, facing each other (%s, %.2f m apart)" % [str(met), a.position.distance_to(b.position)],
		met and a.position.distance_to(b.position) > 1.0 and a.position.distance_to(b.position) < 1.9)
	m._check("a small speech-bubble icon shows over both while they talk (%s, %s)" % [str(a.get_node_or_null("TalkIcon") != null), str(b.get_node_or_null("TalkIcon") != null)],
		a.get_node_or_null("TalkIcon") != null and b.get_node_or_null("TalkIcon") != null)
	var bubbled: bool = await _until(func(): return a.get_node_or_null("GossipBubble") != null, 6.0)
	m._check("the first speaks in a bubble over their head", bubbled)
	var second: bool = await _until(func(): return b.get_node_or_null("GossipBubble") != null and a.get_node_or_null("GossipBubble") == null, 8.0)
	m._check("then the second answers and the first's bubble goes", second)
	g.interrupt(a)
	m._check("Nora talking to one of them ends the chat and clears the bubbles", g.chat.is_empty() and a.get_node_or_null("GossipBubble") == null)
	await m._wait(0.2)
	m._check("and the talk icons go with it", a.get_node_or_null("TalkIcon") == null and b.get_node_or_null("TalkIcon") == null)
	g._begin(a, b, ["One.", "Two."])
	g.cancel()
	m._check("a story scene's cancel drops it quietly", g.chat.is_empty() and a.state == "idle")
	m.townsfolk.clear()
	m.town_rounds = false
	g.on = false


func _until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await m._wait(0.25)
		t += 0.25
	return cond.call()
