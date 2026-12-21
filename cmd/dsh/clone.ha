// clone — Dash laver kopier af sig selv (0.19 «Ronana»): kør den samme fn
// parallelt i flere processer og få alle svarene tilbage som en liste.
//   fn regn(i) { return i * i }
//   let svar = clone(4, regn)              # regn(0) … regn(3) på én gang → [0, 1, 4, 9]
//   let små = clone(billeder, lav_thumb)   # én klon pr. element i listen
// Hver klon er sin egen proces (fork), ligesom splash — så de kører virkelig
// samtidig, og en klon, der går ned, kan ikke ødelægge de andre. Der kører
// højst én klon pr. CPU-kerne ad gangen.
// Svarene sendes tilbage gennem et rør i et lille tekstformat (ser/deser):
// tal, tekst, true/false, nil, lister og maps.
use fmt;
use io;
use memio;
use os;
use os::exec;
use strconv;
use strings;

fn ser(m: *memio::stream, v: value) void = {
	match (v) {
	case let i: i64 =>
		fmt::fprintf(m, "i{}\n", i)!;
	case let f: f64 =>
		fmt::fprintf(m, "f{}\n", strconv::f64tos(f))!;
	case let s: str =>
		fmt::fprintf(m, "s{}\n", len(s))!;
		io::writeall(m, strings::toutf8(s))!;
	case let b: bool =>
		fmt::fprint(m, if (b) "b1\n" else "b0\n")!;
	case let l: *list =>
		fmt::fprintf(m, "l{}\n", len(l.items))!;
		for (const x .. l.items) ser(m, x);
	case let mp: *mapv =>
		fmt::fprintf(m, "m{}\n", len(mp.keys))!;
		for (let i = 0z; i < len(mp.keys); i += 1) {
			ser(m, mp.keys[i]);
			ser(m, mp.vals[i]);
		};
	case =>
		fmt::fprint(m, "n\n")!;   // nil (og fn'er, som ikke kan sendes)
	};
};

type klonlaeser = struct { b: []u8, p: size };

fn klon_linje(r: *klonlaeser) []u8 = {
	const s = r.p;
	for (r.p < len(r.b) && r.b[r.p] != '\n') r.p += 1;
	const ud = r.b[s..r.p];
	if (r.p < len(r.b)) r.p += 1;
	return ud;
};

fn deser(r: *klonlaeser) value = {
	if (r.p >= len(r.b)) return nilv;
	const l = klon_linje(r);
	if (len(l) == 0) return nilv;
	const rest = strings::fromutf8_unsafe(l[1..]);
	switch (l[0]: rune) {
	case 'i' =>
		match (strconv::stoi64(rest)) {
		case let n: i64 => return n;
		case => return nilv;
		};
	case 'f' =>
		match (strconv::stof64(rest)) {
		case let f: f64 => return f;
		case => return nilv;
		};
	case 's' =>
		const n = match (strconv::stoz(rest)) {
		case let n: size => yield n;
		case => return nilv;
		};
		if (r.p + n > len(r.b)) return nilv;
		const s = strings::dup(strings::fromutf8_unsafe(r.b[r.p..r.p + n]))!;
		r.p += n;
		return s;
	case 'b' =>
		return rest == "1";
	case 'l' =>
		const n = match (strconv::stoz(rest)) {
		case let n: size => yield n;
		case => return nilv;
		};
		let items: []value = [];
		for (let i = 0z; i < n; i += 1) append(items, deser(r))!;
		return newlist(items);
	case 'm' =>
		const n = match (strconv::stoz(rest)) {
		case let n: size => yield n;
		case => return nilv;
		};
		let k: []value = [];
		let vs: []value = [];
		for (let i = 0z; i < n; i += 1) {
			append(k, deser(r))!;
			append(vs, deser(r))!;
		};
		return alloc(mapv { keys = k, vals = vs })!;
	case =>
		return nilv;
	};
};

// det en klon gør: kalder fn'en og skriver svaret i røret
fn klon_barn(f: *func, x: value, w: io::file, line: int) (void | failed) = {
	const v = call_fn(f, [x], line)?;
	let m = memio::dynamic();
	ser(&m, v);
	io::writeall(w, memio::buffer(&m))!;
};

// clone(n, fn) eller clone(liste, fn) → liste med svarene, i samme rækkefølge
fn klon(args: []value, line: int) (value | failed) = {
	need("clone", args, 2, line)?;
	const f = match (args[1]) {
	case let f: *func => yield f;
	case => return dief(line, "clone() vil have en fn som andet argument, fik {}", typename(args[1]));
	};
	let input: []value = [];
	defer free(input);
	match (args[0]) {
	case let n: i64 =>
		if (n < 0) return die(line, "clone(): antallet skal være 0 eller mere");
		for (let i = 0i64; i < n; i += 1) append(input, i)!;
	case let l: *list =>
		append(input, l.items...)!;
	case =>
		return dief(line, "clone() vil have et antal eller en liste først, fik {}", typename(args[0]));
	};

	let svar: []value = [];
	const k = kerner();
	let bad = 0z;
	let start = 0z;
	for (start < len(input)) {
		const slut = if (start + k < len(input)) start + k else len(input);
		let procs: []exec::process = [];
		let roer: []io::file = [];
		defer free(procs);
		defer free(roer);
		flush_out();
		for (let i = start; i < slut; i += 1) {
			const (r, w) = exec::pipe();
			match (exec::fork()) {
			case void =>
				// klonen: kør fn'en og send svaret hjem
				io::close(r)!;
				const ok = klon_barn(f, input[i], w, line);
				io::close(w)!;
				flush_out();
				if (ok is failed) {
					report_error();
					os::exit(1);
				};
				os::exit(0);
			case let p: exec::process =>
				io::close(w)!;
				append(procs, p)!;
				append(roer, r)!;
			case let err: exec::error =>
				io::close(r)!;
				io::close(w)!;
				return dief(line, "clone(): kunne ikke starte en klon: {}", exec::strerror(err));
			};
		};
		// hent svarene i rækkefølge (hver klon venter kun på sit eget rør)
		for (let j = 0z; j < len(procs); j += 1) {
			const data = io::drain(roer[j])!;
			io::close(roer[j])!;
			let ok = false;
			match (exec::wait(&procs[j])) {
			case let st: exec::status => ok = exec::check(&st) is void;
			case => ok = false;
			};
			if (!ok) {
				bad += 1;
				append(svar, nilv)!;
			} else {
				let r = klonlaeser { b = data, p = 0 };
				append(svar, deser(&r))!;
			};
			free(data);
		};
		start = slut;
	};
	if (bad > 0) return dief(line, "clone(): {} af {} kloner snublede", bad, len(input));
	return newlist(svar);
};
