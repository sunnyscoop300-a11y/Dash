// afterimage — efterbilleder (0.19 «Ronana»): gem tidligere tilstande af en værdi
// og hent dem igen, fx til fortryd i et vindue.
//   afterimage("cover", cover)        gem et billede af værdien (lister og maps kopieres helt)
//   afterimage("cover", cover, 100)   … og husk op til 100 billeder (standard 50)
//   cover = rewind("cover")           tag det nyeste billede tilbage (fortryd) — nil når der ikke er flere
//   past("cover", 2)                  kig 2 billeder tilbage uden at fjerne noget (1 = det nyeste)
//   afterimages("cover")              alle billederne som en liste, ældste først
// Hvert navn er sit eget spor; sporene lever, så længe scriptet kører.
use strings;

type spor = struct { navn: str, max: size, billeder: []value };
let efterbilleder: []spor = [];

def AI_MAX: size = 50;

fn spor_find(navn: str) nullable *spor = {
	for (let i = 0z; i < len(efterbilleder); i += 1) {
		if (efterbilleder[i].navn == navn) return &efterbilleder[i];
	};
	return null;
};

fn spor_lav(navn: str) *spor = {
	match (spor_find(navn)) {
	case let s: *spor => return s;
	case null => void;
	};
	append(efterbilleder, spor { navn = strings::dup(navn)!, max = AI_MAX, billeder = [] })!;
	return &efterbilleder[len(efterbilleder) - 1];
};

// en ægte kopi, så senere ændringer i listen/mappet ikke ændrer billedet
fn dyb_kopi(v: value) value = {
	match (v) {
	case let s: str => return strings::dup(s)!;
	case let l: *list =>
		let ny: []value = [];
		for (const x .. l.items) append(ny, dyb_kopi(x))!;
		return newlist(ny);
	case let m: *mapv =>
		let k: []value = [];
		let vs: []value = [];
		for (const x .. m.keys) append(k, dyb_kopi(x))!;
		for (const x .. m.vals) append(vs, dyb_kopi(x))!;
		return alloc(mapv { keys = k, vals = vs })!;
	case => return v;
	};
};

// afterimage(navn, værdi [, max]) → værdien (så man kan skrive x = afterimage("x", nyt))
fn ai_gem(args: []value, line: int) (value | failed) = {
	if (len(args) < 2 || len(args) > 3) {
		return dief(line, "afterimage() vil have et navn og en værdi: afterimage(\"cover\", cover)");
	};
	const s = spor_lav(tostr(args[0]));
	if (len(args) == 3) {
		const n = int_arg("afterimage", args[2], line)?;
		if (n < 1) return die(line, "afterimage(): der skal kunne gemmes mindst 1 billede");
		s.max = n: size;
	};
	append(s.billeder, dyb_kopi(args[1]))!;
	for (len(s.billeder) > s.max) delete(s.billeder[0]);
	return args[1];
};

// rewind(navn) → det nyeste billede, som samtidig fjernes (nil når sporet er tomt)
fn ai_rewind(args: []value, line: int) (value | failed) = {
	need("rewind", args, 1, line)?;
	const s = match (spor_find(tostr(args[0]))) {
	case null => return nilv;
	case let p: *spor => yield p;
	};
	if (len(s.billeder) == 0) return nilv;
	const v = s.billeder[len(s.billeder) - 1];
	delete(s.billeder[len(s.billeder) - 1]);
	return v;
};

// past(navn [, n]) → billedet n skridt tilbage (1 = det nyeste), uden at fjerne det
fn ai_past(args: []value, line: int) (value | failed) = {
	if (len(args) < 1 || len(args) > 2) {
		return dief(line, "past() vil have et navn og evt. hvor langt tilbage: past(\"cover\", 1)");
	};
	let n = 1i64;
	if (len(args) == 2) n = int_arg("past", args[1], line)?;
	const s = match (spor_find(tostr(args[0]))) {
	case null => return nilv;
	case let p: *spor => yield p;
	};
	if (n < 1 || n: size > len(s.billeder)) return nilv;
	return dyb_kopi(s.billeder[len(s.billeder) - n: size]);
};

// afterimages(navn) → alle billederne som en liste, ældste først
fn ai_alle(args: []value, line: int) (value | failed) = {
	need("afterimages", args, 1, line)?;
	let ud: []value = [];
	match (spor_find(tostr(args[0]))) {
	case null => void;
	case let s: *spor =>
		for (const b .. s.billeder) append(ud, dyb_kopi(b))!;
	};
	return newlist(ud);
};
