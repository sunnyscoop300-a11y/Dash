// Built-in functions, methods (.trim(), .push(...)) and properties (.len).
use bufio;
use bytes;
use fmt;
use fs;
use glob;
use io;
use math;
use math::random;
use os;
use os::exec;
use path;
use strconv;
use strings;
use time;

fn need(name: str, args: []value, n: size, line: int) (void | failed) = {
	if (len(args) != n) {
		return dief(line, "{}() vil have {} argumenter, fik {}", name, n, len(args));
	};
};

fn int_arg(name: str, v: value, line: int) (i64 | failed) = match (v) {
case let i: i64 => yield i;
case let f: f64 => yield f: i64;
case => yield dief(line, "{}() vil have et tal, fik {}", name, typename(v));
};

fn num_arg(name: str, v: value, line: int) (f64 | failed) = match (num(v)) {
case let f: f64 => yield f;
case void => yield dief(line, "{}() vil have et tal, fik {}", name, typename(v));
};

fn str_arg(name: str, v: value, line: int) (str | failed) = match (v) {
case let s: str => yield s;
case => yield dief(line, "{}() vil have en tekst, fik {}", name, typename(v));
};

// "~/x" -> "/home/tux/x"
fn expanduser(p: str) str = {
	if (p == "~") return home();
	if (strings::hasprefix(p, "~/")) return strings::concat(home(), strings::trimprefix(p, "~"))!;
	return p;
};

fn less(a: value, b: value) bool = {
	match (a) {
	case let x: str =>
		match (b) { case let y: str => return strings::compare(x, y) < 0; case => void; };
	case => void;
	};
	match (num(a)) {
	case let x: f64 =>
		match (num(b)) { case let y: f64 => return x < y; case void => void; };
	case void => void;
	};
	return false;
};

fn sorted(items: []value) []value = {
	let out: []value = [];
	append(out, items...)!;
	// insertion sort: lists in scripts are small, and it is stable
	for (let i = 1z; i < len(out); i += 1) {
		const v = out[i];
		let j = i;
		for (j > 0 && less(v, out[j - 1]); j -= 1) out[j] = out[j - 1];
		out[j] = v;
	};
	return out;
};

fn extreme(name: str, args: []value, want_max: bool, line: int) (value | failed) = {
	const items = if (len(args) == 1 && args[0] is *list) (args[0] as *list).items else args;
	if (len(items) == 0) return dief(line, "{}() af ingenting", name);
	let best = items[0];
	for (let v .. items[1..]) {
		if (if (want_max) less(best, v) else less(v, best)) best = v;
	};
	return best;
};

fn write_file(name: str, args: []value, flags: fs::flag, line: int) (value | failed) = {
	need(name, args, 2, line)?;
	const p = expanduser(str_arg(name, args[0], line)?);
	const f = match (os::create(p, 0o644, flags)) {
	case let f: io::file => yield f;
	case let err: fs::error => return dief(line, "{}(): kan ikke skrive '{}': {}", name, p, fs::strerror(err));
	};
	io_ok(io::writeall(f, strings::toutf8(tostr(args[1]))));
	close(f);
	return nilv;
};

let rng: random::random = 0;
let rng_ready = false;

fn call(name: str, args: []value, line: int) (value | failed) = {
	if (strings::hasprefix(name, "parr.")) return parr_call(name, args, line);
	switch (name) {
	case "print" =>
		for (let i = 0z; i < len(args); i += 1) {
			if (i > 0) fmt::print(" ")!;
			fmt::print(tostr(args[i]))!;
		};
		fmt::println()!;
		return nilv;
	case "vinder" =>
		// hvem vandt sidste race? (1, 2, 3 …)
		return race_vinder;
	case "len" =>
		need(name, args, 1, line)?;
		return attr(args[0], "len", line);
	case "str" =>
		need(name, args, 1, line)?;
		return tostr(args[0]);
	case "int" =>
		need(name, args, 1, line)?;
		match (args[0]) {
		case let i: i64 => return i;
		case let f: f64 => return f: i64;
		case let s: str =>
			match (strconv::stoi64(strings::trim(s))) {
			case let i: i64 => return i;
			case => return dief(line, "'{}' er ikke et heltal", s);
			};
		case => return dief(line, "int() virker ikke på en {}", typename(args[0]));
		};
	case "float" =>
		need(name, args, 1, line)?;
		match (args[0]) {
		case let s: str =>
			match (strconv::stof64(strings::trim(s))) {
			case let f: f64 => return f;
			case => return dief(line, "'{}' er ikke et tal", s);
			};
		case => return num_arg(name, args[0], line)?;
		};
	case "type" =>
		need(name, args, 1, line)?;
		return typename(args[0]);
	case "range" =>
		let a = 0i64, b = 0i64, step = 1i64;
		switch (len(args)) {
		case 1 => b = int_arg(name, args[0], line)?;
		case 2, 3 =>
			a = int_arg(name, args[0], line)?;
			b = int_arg(name, args[1], line)?;
			if (len(args) == 3) step = int_arg(name, args[2], line)?;
		case => return die(line, "range() vil have 1-3 argumenter");
		};
		if (step == 0) return die(line, "range() med skridt 0");
		let items: []value = [];
		for (let i = a; if (step > 0) i < b else i > b; i += step) append(items, i)!;
		return newlist(items);
	case "env" =>
		const key = tostr(args[0]);
		match (os::getenv(key)) {
		case let s: str => return s;
		case void => return if (len(args) > 1) args[1] else nilv;
		};
	case "exists" =>
		need(name, args, 1, line)?;
		return os::exists(expanduser(tostr(args[0])));
	case "is_dir", "is_file" =>
		need(name, args, 1, line)?;
		// os::stat kigger på selve et symlink — følg det, som test -d gør
		// (fx ~/storage/pictures i Termux, der peger ind i Android)
		let p = expanduser(tostr(args[0]));
		match (os::stat(p)) {
		case let st: fs::filestat =>
			if (fs::islink(st.mode)) {
				match (os::realpath(p)) {
				case let real: str => p = real;
				case fs::error => return false;
				};
			} else {
				return if (name == "is_dir") fs::isdir(st.mode) else fs::isfile(st.mode);
			};
		case fs::error => return false;
		};
		match (os::stat(p)) {
		case let st: fs::filestat =>
			return if (name == "is_dir") fs::isdir(st.mode) else fs::isfile(st.mode);
		case fs::error => return false;
		};
	case "wait" =>
		need(name, args, 1, line)?;
		return job_wait(args[0], line)?;
	case "running" =>
		need(name, args, 1, line)?;
		return job_running(args[0], line)?;
	case "kill" =>
		if (len(args) < 1 || len(args) > 2) return dief(line, "kill() vil have et job og evt. et signal: kill(job) eller kill(job, \"STOP\")");
		job_kill(args[0], if (len(args) == 2) tostr(args[1]) else "TERM", line)?;
		return nilv;
	// Dash' kræfter (kraefter.ha)
	case "freeze" =>
		need(name, args, 1, line)?;
		job_kill(args[0], "STOP", line)?;
		return nilv;
	case "thaw" =>
		need(name, args, 1, line)?;
		job_kill(args[0], "CONT", line)?;
		return nilv;
	case "boost" =>
		need(name, args, 1, line)?;
		job_boost(args[0], line)?;
		return nilv;
	case "friction" =>
		friction(args, line)?;
		return nilv;
	// efterbilleder (afterimage.ha)
	case "afterimage" =>
		return ai_gem(args, line)?;
	case "rewind" =>
		return ai_rewind(args, line)?;
	case "past" =>
		return ai_past(args, line)?;
	case "afterimages" =>
		return ai_alle(args, line)?;
	// kloner (clone.ha)
	case "clone" =>
		return klon(args, line)?;
	case "which" =>
		need(name, args, 1, line)?;
		match (exec::lookup(tostr(args[0]))) {
		case let s: str => return strings::dup(s)!;
		case => return nilv;
		};
	case "read" =>
		need(name, args, 1, line)?;
		const p = expanduser(str_arg(name, args[0], line)?);
		const f = match (os::open(p)) {
		case let f: io::file => yield f;
		case let err: fs::error => return dief(line, "read(): kan ikke læse '{}': {}", p, fs::strerror(err));
		};
		const data = io::drain(f)!;
		close(f);
		return strings::fromutf8_unsafe(data);
	case "write" =>
		return write_file(name, args, fs::flag::WRONLY | fs::flag::TRUNC | fs::flag::CREATE, line);
	case "append" =>
		return write_file(name, args, fs::flag::WRONLY | fs::flag::APPEND | fs::flag::CREATE, line);
	case "glob" =>
		need(name, args, 1, line)?;
		let gen = glob::glob(expanduser(str_arg(name, args[0], line)?))!;
		defer glob::finish(&gen);
		let found: []value = [];
		for (true) {
			match (glob::next(&gen)) {
			case let s: str => append(found, strings::dup(s)!)!;
			case done => break;
			case glob::failure => continue;
			case nomem => abort("out of memory");
			};
		};
		return newlist(sorted(found));
	case "input" =>
		if (len(args) > 0) {
			fmt::print(tostr(args[0]))!;
		};
		flush_out();
		match (bufio::read_line(os::stdin_file)) {
		case let b: []u8 => return strings::fromutf8_unsafe(b);
		case => return nilv;
		};
	case "now" =>
		const t = time::now(time::clock::REALTIME);
		return t.sec: f64 + t.nsec: f64 / 1000000000.0;
	case "sleep" =>
		need(name, args, 1, line)?;
		const s = num_arg(name, args[0], line)?;
		reap_bg();
		time::sleep((s * 1000000000.0): i64: time::duration);
		reap_bg();
		return nilv;
	case "round" =>
		const x = num_arg(name, args[0], line)?;
		if (len(args) < 2) return math::roundf64(x): i64;
		const k = math::powf64(10.0, int_arg(name, args[1], line)?: f64);
		return math::roundf64(x * k) / k;
	case "sin" =>
		need(name, args, 1, line)?;
		return math::sinf64(num_arg(name, args[0], line)?);
	case "cos" =>
		need(name, args, 1, line)?;
		return math::cosf64(num_arg(name, args[0], line)?);
	case "sqrt" =>
		need(name, args, 1, line)?;
		const x = num_arg(name, args[0], line)?;
		if (x < 0.0) return dief(line, "sqrt() af et negativt tal ({})", ftostr(x));
		return math::sqrtf64(x);
	case "floor" =>
		need(name, args, 1, line)?;
		return math::floorf64(num_arg(name, args[0], line)?): i64;
	case "random" =>
		// random() → 0.0-1.0, random(n) → 0..n-1, random(a, b) → a..b
		if (!rng_ready) {
			const a = time::now(time::clock::REALTIME), b = time::now(time::clock::MONOTONIC);
			rng = random::init((a.sec: u64 * 1000000007) ^ a.nsec: u64 ^ (b.nsec: u64 << 20));
			rng_ready = true;
		};
		switch (len(args)) {
		case 0 => return random::f64rand(&rng);
		case 1 =>
			const n = int_arg(name, args[0], line)?;
			if (n <= 0) return dief(line, "random({}): tallet skal være over 0", n);
			return random::u64n(&rng, n: u64): i64;
		case 2 =>
			const a = int_arg(name, args[0], line)?, b = int_arg(name, args[1], line)?;
			if (b < a) return dief(line, "random({}, {}): det andet tal skal være størst", a, b);
			return a + random::u64n(&rng, (b - a + 1): u64): i64;
		case => return die(line, "random() vil have 0-2 argumenter");
		};
	case "abs" =>
		need(name, args, 1, line)?;
		match (args[0]) {
		case let i: i64 => return if (i < 0) -i else i;
		case => return math::absf64(num_arg(name, args[0], line)?);
		};
	case "min" => return extreme(name, args, false, line);
	case "max" => return extreme(name, args, true, line);
	case "cwd" => return strings::dup(os::getcwd())!;
	case "ask" => return ask(args, line);
	case "menu" => return menu(args, line);
	case "progress" => return progress(args, line);
	case =>
		match (mem_call(name, args, line)) {
		case let v: value => return v;
		case failed => return failed;
		case void => void;
		};
		match (jj_call(name, args, line)) {
		case let v: value => return v;
		case failed => return failed;
		case void => void;
		};
		dief(line, "ukendt funktion '{}()'", name): void;
		let cands: []str = [];
		append(cands, BUILTIN_FNS...)!;
		append(cands, JJ_FNS...)!;
		sethint(hint_from(name, cands));
		return failed;
	};
};

// --- ask / menu / progress ---

fn tty_col(code: str) str = if (is_tty(os::stdout_file)) code else "";

fn read_answer() (str | void) = {
	flush_out();
	match (bufio::read_line(os::stdin_file)) {
	case let b: []u8 => return strings::trim(strings::fromutf8_unsafe(b));
	case => return;
	};
};

// ask("Slet filen?")        → true/false, Enter = nej
// ask("Fortsæt?", true)     → Enter = ja
fn ask(args: []value, line: int) (value | failed) = {
	if (len(args) < 1) return die(line, "ask() vil have et spørgsmål");
	const standard = len(args) > 1 && truthy(args[1]);
	fmt::printf("{}?{} {} {} ", tty_col("\x1b[1;38;5;208m"), tty_col("\x1b[0m"),
		tostr(args[0]), if (standard) "[J/n]" else "[j/N]")!;
	const a = match (read_answer()) {
	case let s: str => yield casemap(s, false);
	case void =>
		fmt::println()!;
		return standard;
	};
	if (a == "") return standard;
	return a == "j" || a == "ja" || a == "y" || a == "yes";
};

// menu(["jade", "bines"], "Vælg et spil") → det valgte, eller nil (Enter)
fn menu(args: []value, line: int) (value | failed) = {
	if (len(args) < 1) return die(line, "menu() vil have en liste");
	const items = match (args[0]) {
	case let l: *list => yield l.items;
	case => return dief(line, "menu() vil have en liste, fik {}", typename(args[0]));
	};
	if (len(items) == 0) return die(line, "menu() med en tom liste");
	const acc = tty_col("\x1b[1;38;5;208m"), rst = tty_col("\x1b[0m");
	if (len(args) > 1) fmt::printfln("{}{}{}", tty_col("\x1b[1m"), tostr(args[1]), rst)!;
	for (let i = 0z; i < len(items); i += 1) {
		fmt::printfln("  {}{:2}{}  {}", acc, i + 1, rst, tostr(items[i]))!;
	};
	for (true) {
		fmt::printf("Vælg 1-{} (Enter = afbryd): ", len(items))!;
		const a = match (read_answer()) {
		case let s: str => yield s;
		case void =>
			fmt::println()!;
			return nilv;
		};
		if (a == "") return nilv;
		match (strconv::stoi64(a)) {
		case let n: i64 =>
			if (n >= 1 && n <= len(items): i64) return items[n - 1];
		case => void;
		};
		fmt::printfln("{}  ✘ skriv et tal mellem 1 og {}{}", tty_col("\x1b[31m"), len(items), rst)!;
	};
};

// progress(42, "henter...") → den lilla bjælke på samme linje; ny linje ved 100
fn progress(args: []value, line: int) (value | failed) = {
	if (len(args) < 1) return die(line, "progress() vil have et tal (0-100)");
	let pct = int_arg("progress", args[0], line)?;
	if (pct < 0) pct = 0;
	if (pct > 100) pct = 100;
	const fill = (pct / 5): size;
	let bar: []u8 = [];
	defer free(bar);
	for (let i = 0z; i < 20; i += 1) {
		append(bar, strings::toutf8(if (i < fill) "█" else "░")...)!;
	};
	const tekst = if (len(args) > 1) tostr(args[1]) else "";
	const tty = is_tty(os::stdout_file);
	fmt::printf("{}  {}{}{} {:3}%  {}", if (tty) "\r\x1b[K" else "",
		tty_col("\x1b[38;5;141m"), strings::fromutf8_unsafe(bar), tty_col("\x1b[0m"),
		pct, tekst)!;
	if (pct >= 100 || !tty) fmt::println()!;
	flush_out();
	return nilv;
};

// --- properties: .len .name .first ... ---

fn attr(obj: value, name: str, line: int) (value | failed) = {
	match (obj) {
	case let l: *list =>
		switch (name) {
		case "len" => return len(l.items): i64;
		case "first" => return if (len(l.items) > 0) l.items[0] else nilv;
		case "last" => return if (len(l.items) > 0) l.items[len(l.items) - 1] else nilv;
		case => void;
		};
	case let s: str =>
		switch (name) {
		case "len" => return len(s): i64;
		case "name" => return path_name(s);
		case "dir" =>
			match (byte_rindex(s, '/')) {
			case let i: size => return byte_sub(s, 0, i);
			case void => return "";
			};
		case "stem" =>
			const n = path_name(s);
			match (byte_rindex(n, '.')) {
			case let i: size => return if (i == 0) n else byte_sub(n, 0, i);
			case void => return n;
			};
		case "chars" =>
			// bogstaver, ikke bytes: "Høst".chars → ["H", "ø", "s", "t"]
			let parts: []value = [];
			let it = strings::iter(s);
			for (let r => strings::next(&it)) {
				append(parts, strings::fromrunes([r])!)!;
			};
			return newlist(parts);
		case "ext" =>
			const n = path_name(s);
			match (byte_rindex(n, '.')) {
			case let i: size => return if (i == 0) "" else byte_sub(n, i, len(n));
			case void => return "";
			};
		case => void;
		};
	case let m: *mapv =>
		switch (name) {
		case "len" => return len(m.keys): i64;
		case "keys" =>
			let k: []value = [];
			append(k, m.keys...)!;
			return newlist(k);
		case "values" =>
			let v: []value = [];
			append(v, m.vals...)!;
			return newlist(v);
		case =>
			match (map_find(m, name)) {
			case let i: size => return m.vals[i];
			case void => return nilv;
			};
		};
	case => void;
	};
	return dief(line, "en {} har ingen egenskab '.{}'", typename(obj), name);
};

// Splits on the whole separator text (like Python), keeping empty parts.
fn split_str(s: str, sep: str) []str = {
	let out: []str = [];
	let rest = strings::toutf8(s);
	const sb = strings::toutf8(sep);
	for (true) {
		match (bytes::index(rest, sb)) {
		case let i: size =>
			append(out, strings::fromutf8_unsafe(rest[..i]))!;
			rest = rest[i + len(sb)..];
		case void =>
			append(out, strings::fromutf8_unsafe(rest))!;
			return out;
		};
	};
};

// Upper/lower case for ASCII and Latin-1, so æøå work too.
fn casemap(s: str, up: bool) str = {
	let out: []rune = [];
	let it = strings::iter(s);
	for (let r => strings::next(&it)) {
		const c = r: u32;
		if (up && ((c >= 'a' && c <= 'z') || (c >= 0xe0 && c <= 0xfe && c != 0xf7))) {
			append(out, (c - 0x20): rune)!;
		} else if (!up && ((c >= 'A' && c <= 'Z') || (c >= 0xc0 && c <= 0xde && c != 0xd7))) {
			append(out, (c + 0x20): rune)!;
		} else {
			append(out, r)!;
		};
	};
	defer free(out);
	return strings::fromrunes(out)!;
};

fn path_name(s: str) str = match (byte_rindex(s, '/')) {
case let i: size => yield byte_sub(s, i + 1, len(s));
case void => yield s;
};

// Stier regnes i bytes: strings::rindex giver en byte-plads, men strings::sub
// tæller bogstaver, så "Fünfunddreißig/x.mp3".dir blev forkert med æøå/ü/ß.
fn byte_rindex(s: str, c: u8) (size | void) = bytes::rindex(strings::toutf8(s), c);

fn byte_sub(s: str, a: size, b: size) str =
	strings::dup(strings::fromutf8_unsafe(strings::toutf8(s)[a..b]))!;

// --- methods: .trim() .push(x) ... ---

fn margs(name: str, args: []value, n: size, line: int) (void | failed) = {
	if (len(args) != n) {
		return dief(line, ".{}() vil have {} argumenter, fik {}", name, n, len(args));
	};
};

fn method(obj: value, name: str, args: []value, line: int) (value | failed) = {
	match (obj) {
	case let s: str =>
		switch (name) {
		case "trim" => return strings::trim(s);
		case "upper" => return casemap(s, true);
		case "lower" => return casemap(s, false);
		case "replace" =>
			margs(name, args, 2, line)?;
			return strings::multireplace(s, (tostr(args[0]), tostr(args[1])))!;
		case "contains" =>
			margs(name, args, 1, line)?;
			return strings::contains(s, tostr(args[0]));
		case "starts_with" =>
			margs(name, args, 1, line)?;
			return strings::hasprefix(s, tostr(args[0]));
		case "ends_with" =>
			margs(name, args, 1, line)?;
			return strings::hassuffix(s, tostr(args[0]));
		case "repeat" =>
			margs(name, args, 1, line)?;
			const n = int_arg(name, args[0], line)?;
			let out: []u8 = [];
			for (let i = 0i64; i < n; i += 1) append(out, strings::toutf8(s)...)!;
			return strings::fromutf8_unsafe(out);
		case "split" =>
			let parts: []value = [];
			if (len(args) == 0) {
				// on any whitespace, no empty parts
				let tok = strings::tokenize(strings::trim(s), " ");
				for (let t => strings::next_token(&tok)) {
					let tok2 = strings::tokenize(t, "\t");
					for (let t2 => strings::next_token(&tok2)) {
						let tok3 = strings::tokenize(t2, "\n");
						for (let t3 => strings::next_token(&tok3)) {
							if (len(t3) > 0) append(parts, t3)!;
						};
					};
				};
			} else {
				const sep = tostr(args[0]);
				if (len(sep) == 0) return die(line, ".split() med tom separator");
				for (let p .. split_str(s, sep)) append(parts, p)!;
			};
			return newlist(parts);
		case "lines" =>
			let parts: []value = [];
			const t = strings::rtrim(s, '\n');
			if (len(t) > 0) {
				for (let p .. split_str(t, "\n")) append(parts, strings::rtrim(p, '\r'))!;
			};
			return newlist(parts);
		case => void;
		};
	case let l: *list =>
		switch (name) {
		case "push" =>
			margs(name, args, 1, line)?;
			append(l.items, args[0])!;
			return nilv;
		case "pop" =>
			if (len(l.items) == 0) return nilv;
			const v = l.items[len(l.items) - 1];
			delete(l.items[len(l.items) - 1]);
			return v;
		case "join" =>
			const sep = if (len(args) > 0) tostr(args[0]) else "";
			let out: []u8 = [];
			for (let i = 0z; i < len(l.items); i += 1) {
				if (i > 0) append(out, strings::toutf8(sep)...)!;
				append(out, strings::toutf8(tostr(l.items[i]))...)!;
			};
			return strings::fromutf8_unsafe(out);
		case "contains" =>
			margs(name, args, 1, line)?;
			for (let v .. l.items) if (equal(v, args[0])) return true;
			return false;
		case "sort" => return newlist(sorted(l.items));
		case "reverse" =>
			let out: []value = [];
			for (let i = len(l.items); i > 0; i -= 1) append(out, l.items[i - 1])!;
			return newlist(out);
		case "map", "filter" =>
			margs(name, args, 1, line)?;
			const f = match (args[0]) {
			case let f: *func => yield f;
			case => return dief(line, ".{}() vil have en fn, fik {}", name, typename(args[0]));
			};
			let out: []value = [];
			for (let v .. l.items) {
				const r = call_fn(f, [v], line)?;
				if (name == "map") append(out, r)! else if (truthy(r)) append(out, v)!;
			};
			return newlist(out);
		case => void;
		};
	case let m: *mapv =>
		switch (name) {
		case "get" =>
			if (len(args) < 1) return die(line, ".get() vil have en nøgle");
			match (map_find(m, args[0])) {
			case let i: size => return m.vals[i];
			case void => return if (len(args) > 1) args[1] else nilv;
			};
		case "has" =>
			margs(name, args, 1, line)?;
			return map_find(m, args[0]) is size;
		case "remove" =>
			// m.remove(nøgle) → værdien, der blev fjernet (eller nil)
			margs(name, args, 1, line)?;
			match (map_find(m, args[0])) {
			case let i: size =>
				const v = m.vals[i];
				delete(m.keys[i]);
				delete(m.vals[i]);
				return v;
			case void => return nilv;
			};
		case => void;
		};
	case => void;
	};
	return dief(line, "en {} har ingen metode '.{}()'", typename(obj), name);
};

// Antal CPU-kerner til splash-løkker: /sys/devices/system/cpu/online
// ("0-15" → 16, "0-3,6-7" → 6). Kan den ikke læses, bruges 4.
fn kerner() size = {
	const f = match (os::open("/sys/devices/system/cpu/online")) {
	case let f: io::file => yield f;
	case => return 4;
	};
	const data = match (io::drain(f)) {
	case let d: []u8 => yield d;
	case =>
		close(f);
		return 4;
	};
	close(f);
	defer free(data);
	const s = strings::trim(strings::fromutf8_unsafe(data));
	let n = 0z;
	const dele = strings::split(s, ",")!;
	defer free(dele);
	for (let d .. dele) {
		const (a, b) = strings::cut(d, "-");
		const lo = match (strconv::stoz(a)) {
		case let x: size => yield x;
		case => return 4;
		};
		if (b == "") {
			n += 1;
			continue;
		};
		const hi = match (strconv::stoz(b)) {
		case let x: size => yield x;
		case => return 4;
		};
		if (hi >= lo) n += hi - lo + 1;
	};
	return if (n == 0) 4 else n;
};
