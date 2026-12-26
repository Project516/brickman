/*
 * brickman -- Brick Manager for LEGO MINDSTORMS EV3/ev3dev
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 */

/* BatteryMonitor.vala - Shows the battery warnings of brickd */

using Ev3devKit.Ui;

namespace BrickManager {
    /**
     * brickd turns the power off when the battery is empty or too hot. It warns
     * its clients before that.
     */
    public class BatteryMonitor : Object {
        const uint16 BRICKD_PORT = 31313;
        const uint RECONNECT_SECONDS = 10;
        const int64 REPEAT_SECONDS = 600;
        const string WARN = "MSG WARN ";
        const string CRITICAL = "MSG CRITICAL ";

        MessageDialog? dialog;
        string? last_warning;
        int64 last_warning_time;

        public BatteryMonitor () {
            run.begin ();
        }

        async void run () {
            while (true) {
                try {
                    yield listen ();
                } catch (Error err) {
                    debug ("brickd: %s", err.message);
                }
                Timeout.add_seconds (RECONNECT_SECONDS, () => {
                    run.callback ();
                    return Source.REMOVE;
                });
                yield;
            }
        }

        async void listen () throws Error {
            var client = new SocketClient () {
                enable_proxy = false
            };
            var address = new InetSocketAddress (
                new InetAddress.loopback (SocketFamily.IPV4), BRICKD_PORT);
            var connection = yield client.connect_async (address);
            var input = new DataInputStream (connection.input_stream);
            var greeting = yield input.read_line_async ();
            if (greeting == null) {
                return;
            }
            yield connection.output_stream.write_async ("YOU ARE A ROBOT\n".data);

            string? line;
            while ((line = yield input.read_line_async ()) != null) {
                if (line.has_prefix (WARN)) {
                    // The state can go back and forth when the voltage is near
                    // the limit.
                    var warning = line.substring (WARN.length);
                    var now = get_monotonic_time () / TimeSpan.SECOND;
                    if (warning != last_warning || now - last_warning_time >= REPEAT_SECONDS) {
                        last_warning = warning;
                        last_warning_time = now;
                        show_message ("Warning", warning);
                    }
                } else if (line.has_prefix (CRITICAL)) {
                    show_message ("Turning off", line.substring (CRITICAL.length));
                }
            }
        }

        void show_message (string title, string message) {
            if (dialog != null) {
                dialog.close ();
            }
            dialog = new MessageDialog (title, message);
            dialog.show ();
        }
    }
}
