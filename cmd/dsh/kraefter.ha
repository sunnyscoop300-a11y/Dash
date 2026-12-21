// Dash' kræfter (0.19 «Ronana») — styr dine &( … )-jobs mens de kører:
//   freeze(job)              sæt jobbet på pause
//   thaw(job)                lad det køre videre
//   boost(job)               giv jobbet forrang: dine andre &( )-jobs sættes ned i fart
//   friction(job, "mem", "2gb")   jobbet må højst bruge 2 GB hukommelse
//   friction(job, "tid", 60)      jobbet må højst bruge 60 sekunders CPU-tid
//   friction("mem", "4gb")        dsh selv (og alt den starter bagefter) må højst bruge 4 GB
//
// boost og friction bruger renice og prlimit fra util-linux (findes altid på Arch).
// En almindelig bruger må kun sætte et program NED i fart, ikke op — derfor giver
// boost forrang ved at bremse de andre jobs i stedet for at speede ét op.
use ascii;
use fmt;
use os;
use os::exec;
use strconv;
use strings;

// kører et lille hjælpeprogram (renice, prlimit) uden output og giver exitkoden
fn stille_koer(navn: str, args: str...) int = {
	let cmd = match (exec::cmd(navn, args...)) {
	case let c: exec::command => yield c;
	case => return 127;
	};
	exec::addfile(&cmd, os::stdin_file, exec::nullfd)!;
	exec::addfile(&cmd, os::stdout_file, exec::nullfd)!;
	exec::addfile(&cmd, os::stderr_file, exec::nullfd)!;
	let proc = match (exec::start(&cmd)) {
	case let p: exec::process => yield p;
	case => return 127;
	};
	match (exec::wait(&proc)) {
	case let st: exec::status => return exit_code(&st);
	case => return 1;
	};
};

// pid'erne på et jobs processer, der stadig kører
fn job_pids(j: *job, ud: *[]str) void = {
	for (let i = 0z; i < len(j.procs); i += 1) {
		if (j.codes[i] >= 0) continue;
		append(ud, strings::dup(strconv::itos(j.procs[i]: int))!)!;
	};
};

// boost(job): alle dine andre &( )-jobs, der kører, sættes ned i fart (nice 10),
// så det valgte job får CPU'en først.
fn job_boost(v: value, line: int) (void | failed) = {
	const mig = job_get("boost", v, line)?;
	let pids: []str = [];
	defer strings::freeall(pids);
	for (let k = 0z; k < len(jobs); k += 1) {
		const j = &jobs[k];
		if (j == mig) continue;
		job_running((k + 1): i64, line)?;    // opdaterer, hvilke processer der er færdige
		job_pids(j, &pids);
	};
	if (len(pids) == 0) return;
	let args: []str = [];
	defer free(args);
	append(args, ["-n", "10", "-p"]...)!;
	append(args, pids...)!;
	stille_koer("renice", args...);
};

// "500mb", "2gb", "1.5g", "800k", "4096" → antal bytes
fn str_bytes(s: str) (u64 | void) = {
	const lav = ascii::strlower(s)!;
	defer free(lav);
	const t = strings::trim(lav);
	const enheder: [_](str, u64) = [
		("tb", 1u64 << 40), ("gb", 1u64 << 30), ("mb", 1u64 << 20), ("kb", 1u64 << 10),
		("t", 1u64 << 40), ("g", 1u64 << 30), ("m", 1u64 << 20), ("k", 1u64 << 10), ("b", 1u64),
	];
	let tal = t;
	let gange = 1u64;
	for (const e .. enheder) {
		if (strings::hassuffix(t, e.0)) {
			tal = strings::trim(strings::trimsuffix(t, e.0));
			gange = e.1;
			break;
		};
	};
	match (strconv::stof64(tal)) {
	case let f: f64 =>
		if (f <= 0.0) return;
		return (f * (gange: f64)): u64;
	case => return;
	};
};

// friction(job, "mem", "2gb") · friction(job, "tid", 60) · friction("mem", "4gb")
// Når grænsen nås, får programmet en fejl (hukommelse) eller stoppes (tid) —
// i stedet for at hele maskinen går i stå.
fn friction(args: []value, line: int) (void | failed) = {
	let pids: []str = [];
	defer strings::freeall(pids);
	let i = 0z;
	if (len(args) == 3) {
		const j = job_get("friction", args[0], line)?;
		job_running(args[0], line)?;
		job_pids(j, &pids);
		i = 1;
	} else if (len(args) == 2) {
		// dsh' eget proces-id (/proc/self peger på det)
		const selv = match (os::readlink("/proc/self")) {
		case let s: str => yield s;
		case => return die(line, "friction(): kan ikke finde dsh' eget proces-id");
		};
		append(pids, strings::dup(selv)!)!;
	} else {
		return dief(line, "friction() vil have (job, \"mem\", \"2gb\"), (job, \"tid\", 60) eller (\"mem\", \"4gb\")");
	};
	if (len(pids) == 0) return;

	const hvad = ascii::strlower(tostr(args[i]))!;
	defer free(hvad);
	let flag = "";
	switch (hvad) {
	case "mem", "ram", "hukommelse" =>
		const st = tostr(args[i + 1]);
		const b = match (str_bytes(st)) {
		case let n: u64 => yield n;
		case void => return dief(line, "friction(): forstår ikke størrelsen '{}' (skriv fx \"500mb\" eller \"2gb\")", st);
		};
		flag = fmt::asprintf("--data={}", b)!;
	case "tid", "cpu" =>
		const s = int_arg("friction", args[i + 1], line)?;
		if (s <= 0) return dief(line, "friction(): tiden skal være mindst 1 sekund");
		flag = fmt::asprintf("--cpu={}", s)!;
	case =>
		return dief(line, "friction(): kender ikke '{}' (brug \"mem\" eller \"tid\")", hvad);
	};
	defer free(flag);

	    if (!(exec::lookup("prlimit") is str)) {
		return die(line, "friction() skal bruge prlimit (util-linux) — sudo pacman -S util-linux");
	};
	for (const p .. pids) {
		if (stille_koer("prlimit", "--pid", p, flag) != 0) {
			return dief(line, "friction(): prlimit kunne ikke sætte grænsen for proces {}", p);
		};
	};
};
