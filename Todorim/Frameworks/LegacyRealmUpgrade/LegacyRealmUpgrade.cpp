#include "LegacyRealmUpgrade.h"

#include <realm/db.hpp>
#include <realm/history.hpp>
#include <realm/transaction.hpp>

#include <cstdio>
#include <exception>

static int fail(char *message, size_t message_size, const char *reason) noexcept
{
    if (message && message_size > 0) {
        std::snprintf(message, message_size, "%s", reason);
    }
    return 1;
}

extern "C" __attribute__((visibility("default"))) int legacy_realm_upgrade(const char *path, char *message,
                                                                           size_t message_size)
{
    try {
        realm::DBOptions options;
        options.backup_at_file_format_change = false; // 원본 보관은 앱이 직접 한다.
        // realm-cocoa가 쓰는 것과 같은 history 종류로 열어야 앱에서 다시 열 수 있다.
        auto db = realm::DB::create(realm::make_in_realm_history(), path, options);
        db->start_read()->verify();
        db->close();
        return 0;
    }
    catch (const std::exception &e) {
        return fail(message, message_size, e.what());
    }
    catch (...) {
        return fail(message, message_size, "unknown error");
    }
}
