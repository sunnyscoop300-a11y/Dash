// dsh watch fil.Dash [args]: kører scriptet igen, hver gang du gemmer det 👀
// (eller en af de filer, det henter med sprint/import). Godt sammen med Xed:
// gem, og programmet starter forfra med det samme.
use fmt;
use fs;
use io;
use os;
use os::exec;
use strings;
use time;
use unix::signal;

// mappen en fil ligger i ("." hvis ingen)
fn watch_mappe(fil: str) str = {
	const b = strings::toutf8(fil);
	let slut = 0z;
	let fundet = false;
	for (let i = 0z; i < len(b); i += 1) {
		if (b[i] == '/') {
			slut = i;
			fundet = true;
		};
	};
	if (!fundet) return ".";
	return strings::fromutf8_unsafe(b[..slut]);
};

// scriptet og alle filer, det henter med sprint "x" / import "x" (også deres egne)
fn watch_filer(start: str) []str = {
	let alle: []str = [];
	append(alle, strings::dup(start)!)!;
	for (let i = 0z; i < len(alle) && i < 50; i += 1) {
		const f = alle[i];
		const fd = match (os::open(f)) {
		case let fd: io::file => yield fd;
		case => continue;
		};
		const data = match (io::drain(fd)) {
		case let d: []u8 => yield d;
		case =>
			close(fd);
			continue;
		};
		close(fd);
		defer free(data);
		const mappe = watch_mappe(f);
		const linjer = strings::split(strings::fromutf8_unsafe(data), "\n")!;
		defer free(linjer);
		for (let l .. linjer) {
			const t = strings::trim(l);
			let rest = "";
			if (strings::hasprefix(t, "sprint ")) {
				rest = strings::trimprefix(t, "sprint ");
			} else if (strings::hasprefix(t, "import ")) {
				rest = strings::trimprefix(t, "import ");
			} else {
				continue;
			};
			const navn = strings::trim(rest, '"', ' ');
			if (navn == "") continue;
			let sti = strings::concat(mappe, "/", navn)!;
			if (!strings::hassuffix(sti, ".Dash")) {
				const ny = strings::concat(sti, ".Dash")!;
				free(sti);
				sti = ny;
			};
			let kendt = false;
			for (let a .. alle) {
				if (a == sti) kendt = true;
			};
			if (kendt) {
				free(sti);
			} else {
				append(alle, sti)!;
			};
		};
	};
	return alle;
};

// et tal, der ændrer sig, når en af filerne bliver gemt
fn watch_maerke(filer: []str) i64 = {
	let sum = 0i64;
	for (let f .. filer) {
		match (os::stat(f)) {
		case let st: fs::filestat =>
			sum += st.mtime.sec * 1000000000 + st.mtime.nsec + st.sz: i64;
		case =>
			sum += 7;
		};
	};
	return sum;
};

fn watch_start(fil: str, rest: []str) exec::process = {
	let a: []str = [];
	append(a, fil)!;
	append(a, rest...)!;
	let cmd = match (exec::cmd(os::args[0], a...)) {
	case let c: exec::command => yield c;
	case let e: exec::error =>
		fail_and_exit(strings::concat("watch: kan ikke starte dsh: ", exec::strerror(e))!);
	};
	match (exec::start(&cmd)) {
	case let p: exec::process => return p;
	case let e: exec::error =>
		fail_and_exit(strings::concat("watch: kan ikke starte dsh: ", exec::strerror(e))!);
	};
};

// stop det gamle program: pænt først (TERM), og efter 1 sekund med det samme (KILL)
fn watch_stop(proc: *exec::process) void = {
	match (exec::sig(*proc, signal::sig::TERM)) {
	case => void;
	};
	for (let i = 0; i < 20; i += 1) {
		match (exec::peek(proc)) {
		case exec::status => return;
		case void => void;
		case => return;
		};
		time::sleep(50 * time::MILLISECOND);
	};
	match (exec::sig(*proc, signal::sig::KILL)) {
	case => void;
	};
	match (exec::wait(proc)) {
	case => void;
	};
};

fn watch_main(fil: str, rest: []str) never = {
	if (!(os::stat(fil) is fs::filestat)) {
		fail_and_exit(strings::concat("watch: kan ikke finde ", fil)!);
	};
	let filer = watch_filer(fil);
	let maerke = watch_maerke(filer);
	let runde = 1;
	for (true) {
		fmt::errorfln("{}👀 dsh watch{} {} {}· runde {} · gem i din editor for at køre igen · Ctrl+C stopper{}",
			orange(), reset(), fil, dim(), runde, reset())!;
		let proc = watch_start(fil, rest);
		let koerer = true;
		for (true) {
			time::sleep(250 * time::MILLISECOND);
			if (koerer) {
				match (exec::peek(&proc)) {
				case let st: exec::status =>
					koerer = false;
					const kode = exit_code(&st);
					if (kode == 0) {
						fmt::errorfln("{}✔ færdig · venter på, at du gemmer igen …{}", dim(), reset())!;
					} else {
						fmt::errorfln("{}✘ stoppede med kode {} · ret fejlen og gem, så kører den igen{}",
							orange(), kode, reset())!;
					};
				case void => void;
				case => koerer = false;
				};
			};
			const nyt = watch_maerke(filer);
			if (nyt != maerke) {
				// editoren skriver måske stadig — vent et øjeblik
				time::sleep(120 * time::MILLISECOND);
				if (koerer) watch_stop(&proc);
				filer = watch_filer(fil);
				maerke = watch_maerke(filer);
				runde += 1;
				fmt::errorfln("\n{}💾 gemt — kører igen{}", orange(), reset())!;
				break;
			};
		};
	};
};
