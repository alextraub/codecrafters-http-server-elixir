defmodule Server do
  use Application
  alias Request
  alias Response

  # Constants
  defp port, do: 4221

  def start(_type, _args) do
    Supervisor.start_link([{Task, fn -> Server.listen() end}], strategy: :one_for_one)
  end

  def extract_request(data) do
    case data do
      "" ->
        nil

      nil ->
        nil

      _ ->
        [header | body] = String.split(data, "\r\n\r\n", parts: 2)
        [request_line | headers] = String.split(header, "\r\n")
        [method, path, _version] = String.split(request_line, " ")

        %Request{
          method: method,
          path: path,
          headers: headers,
          body: body
        }
    end
  end

  def accept(socket) do
    {:ok, client} = :gen_tcp.accept(socket)

    case :gen_tcp.recv(client, 0) do
      {:ok, data} ->
        case extract_request(data) do
          %Request{method: "GET", path: "/"} ->
            :gen_tcp.send(
              client,
              to_string(%Response{
                status_code: 200,
                reason: "OK"
              })
            )

          %Request{method: "GET", path: _other} ->
            :gen_tcp.send(
              client,
              to_string(%Response{
                status_code: 404,
                reason: "Not Found"
              })
            )

          _ ->
            # Do nothing when no packet is received
            :ok
        end

      _ ->
        :ok
    end

    :gen_tcp.close(client)
    accept(socket)
  end

  def listen() do
    # You can use print statements as follows for debugging, they'll be visible when running tests.
    IO.puts("Logs from your program will appear here!")

    # Since the tester restarts your program quite often, setting SO_REUSEADDR
    # ensures that we don't run into 'Address already in use' errors
    {:ok, socket} = :gen_tcp.listen(port(), [:binary, active: false, reuseaddr: true])
    accept(socket)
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
