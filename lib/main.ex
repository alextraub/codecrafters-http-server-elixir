defmodule Server do
  use Application

  def start(_type, _args) do
    Supervisor.start_link([{Task, fn -> Server.listen() end}], strategy: :one_for_one)
  end

  def build_status_line(code, message \\ "") do
    case message do
      "" -> "HTTP/1.1 #{code}\r\n"
      _ -> "HTTP/1.1 #{code} #{message}\r\n"
    end
  end

  def build_headers(_headers) do
    "\r\n"
  end

  def build_response() do
    "#{build_status_line(200, "OK")}" <> build_headers([])
  end

  def process_request(client) do
    :gen_tcp.send(client, build_response())
  end

  def listen() do
    # You can use print statements as follows for debugging, they'll be visible when running tests.
    IO.puts("Logs from your program will appear here!")

    # Since the tester restarts your program quite often, setting SO_REUSEADDR
    # ensures that we don't run into 'Address already in use' errors
    {:ok, socket} = :gen_tcp.listen(4221, [:binary, active: false, reuseaddr: true])
    {:ok, client} = :gen_tcp.accept(socket)

    process_request(client)
  end
end

defmodule CLI do
  def main(_args) do
    # Start the Server application
    {:ok, _pid} = Application.ensure_all_started(:codecrafters_http_server)

    # Run forever
    Process.sleep(:infinity)
  end
end
