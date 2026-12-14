#include <OS.h>
#include <image.h>
#include <signal.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <syslog.h>

extern "C" {
#include <caml/memory.h>
#include <caml/mlvalues.h>
}

// Logs.level's constructors, in their order: App, Error, Warning, Info, Debug.
static int priority(value level) {
	switch (Int_val(level)) {
	case 0: return LOG_NOTICE;
	case 1: return LOG_ERR;
	case 2: return LOG_WARNING;
	case 3: return LOG_INFO;
	default: return LOG_DEBUG;
	}
}

extern "C" value gui_log(value level, value line) {
	CAMLparam2(level, line);
	syslog(priority(level), "%s", String_val(line));
	CAMLreturn(Val_unit);
}

static void append(char* line, size_t size, const char* format, ...) {
	size_t used = strlen(line);
	if (used + 1 >= size)
		return;
	va_list arguments;
	va_start(arguments, format);
	vsnprintf(line + used, size - used, format, arguments);
	va_end(arguments);
}

// An address as the image it lies in and the offset there, which addr2line
// reads beside the image's symbols.
static void append_place(char* line, size_t size, uintptr_t address) {
	image_info image;
	int32 cookie = 0;
	while (get_next_image_info(B_CURRENT_TEAM, &cookie, &image) == B_OK) {
		uintptr_t text = (uintptr_t)image.text;
		if (address >= text && address < text + image.text_size) {
			const char* name = strrchr(image.name, '/');
			append(line, size, " %s+%#lx", name ? name + 1 : image.name,
				(unsigned long)(address - text));
			return;
		}
	}
	append(line, size, " %#lx", (unsigned long)address);
}

// What a crash leaves for whoever reads the log, since the system's debugger
// may be missing: the frames are followed by their frame pointers, within the
// thread's own stack, and the handler set back so that the crash goes on.
static void report(int number, siginfo_t* info, void* context) {
	ucontext_t* state = (ucontext_t*)context;
#if defined(__aarch64__)
	uintptr_t pc = state->uc_mcontext.elr;
	uintptr_t frame = state->uc_mcontext.x[29];
#elif defined(__x86_64__)
	uintptr_t pc = state->uc_mcontext.rip;
	uintptr_t frame = state->uc_mcontext.rbp;
#else
	uintptr_t pc = 0;
	uintptr_t frame = 0;
#endif
	thread_info thread;
	get_thread_info(find_thread(NULL), &thread);
	char line[4096] = "";
	append(line, sizeof line, "error guitype: %s at %p in thread %d '%s':",
		strsignal(number), info->si_addr, (int)thread.thread, thread.name);
	append_place(line, sizeof line, pc);
#if defined(__aarch64__)
	append_place(line, sizeof line, state->uc_mcontext.lr);
#endif
	uintptr_t bottom = (uintptr_t)thread.stack_base;
	uintptr_t top = (uintptr_t)thread.stack_end;
	for (int depth = 0; depth < 48; depth++) {
		if (frame < bottom || frame + 2 * sizeof(uintptr_t) > top
			|| frame % sizeof(uintptr_t) != 0)
			break;
		uintptr_t* saved = (uintptr_t*)frame;
		if (saved[1] == 0)
			break;
		append_place(line, sizeof line, saved[1]);
		if (saved[0] <= frame)
			break;
		frame = saved[0];
	}
	syslog(LOG_ERR, "%s", line);
}

// The program's file name, which syslog keeps rather than copies.
static char sName[B_FILE_NAME_LENGTH];

extern "C" value gui_log_start(value unit) {
	CAMLparam1(unit);
	image_info image;
	int32 cookie = 0;
	while (get_next_image_info(B_CURRENT_TEAM, &cookie, &image) == B_OK) {
		if (image.type == B_APP_IMAGE) {
			const char* name = strrchr(image.name, '/');
			strlcpy(sName, name ? name + 1 : image.name, sizeof sName);
			openlog(sName, LOG_PID, LOG_USER);
			break;
		}
	}
	struct sigaction action;
	memset(&action, 0, sizeof action);
	action.sa_sigaction = report;
	action.sa_flags = SA_SIGINFO | SA_RESETHAND;
	sigemptyset(&action.sa_mask);
	int signals[] = { SIGSEGV, SIGBUS, SIGILL, SIGFPE };
	for (int number : signals)
		sigaction(number, &action, NULL);
	CAMLreturn(Val_unit);
}
