defmodule ExecutionPlane.HTTP.ActiveAdapterTest do
  use ExUnit.Case, async: false

  alias ExecutionPlane.Admission.Request
  alias ExecutionPlane.ExecutionRequest
  alias ExecutionPlane.Family.HTTPRequest
  alias ExecutionPlane.HTTP
  alias ExecutionPlane.HTTP.RuntimeClientGateway

  test "incremental HTTP delivers only demanded chunks before the terminal result" do
    {server, endpoint} = start_http_server("abcdef")
    request = execution_request(endpoint, "incremental")

    assert {:ok, session} =
             HTTP.active_start(request, self(),
               endpoints: %{"endpoint://test" => endpoint},
               header_policies: %{"headers://test" => %{}},
               http_chunk_bytes: 3
             )

    refute_receive {:execution_plane_http_active, {:output, _payload}}, 50

    assert :ok =
             HTTP.active_send_input(
               session,
               %{"control" => "demand", "count" => 1},
               []
             )

    assert_receive {:execution_plane_http_active,
                    {:output, %{"family" => "http", "stream" => "body", "data" => "abc"}}},
                   1_000

    refute_receive {:execution_plane_http_active, {:output, _payload}}, 50

    assert :ok =
             HTTP.active_send_input(
               session,
               %{"control" => "demand", "count" => 1},
               []
             )

    assert_receive {:execution_plane_http_active,
                    {:output, %{"family" => "http", "stream" => "body", "data" => "def"}}},
                   1_000

    assert_receive {:execution_plane_http_active,
                    {:terminal, "completed", %{status: "succeeded"} = result}}

    assert result.output["status_code"] == 200
    stop_http_server(server)
  end

  test "unary demand returns one semantic result and cancellation reaches httpc lifecycle" do
    {server, endpoint} = start_http_server("ok")
    request = execution_request(endpoint, "unary")

    assert {:ok, session} =
             HTTP.active_start(request, self(),
               endpoints: %{"endpoint://test" => endpoint},
               header_policies: %{"headers://test" => %{}}
             )

    assert :ok =
             HTTP.active_send_input(
               session,
               %{"control" => "demand", "count" => 1},
               []
             )

    assert_receive {:execution_plane_http_active,
                    {:output, %{"execution_result" => %{status: "succeeded"}}}},
                   1_000

    assert_receive {:execution_plane_http_active,
                    {:terminal, "completed", %{status: "succeeded"}}}

    stop_http_server(server)

    {slow_server, slow_endpoint} = start_http_server(:hold)
    slow_request = execution_request(slow_endpoint, "unary")

    assert {:ok, slow_session} =
             HTTP.active_start(slow_request, self(),
               endpoints: %{"endpoint://test" => slow_endpoint},
               header_policies: %{"headers://test" => %{}}
             )

    assert_receive {:http_server_request, ^slow_server}, 1_000
    monitor = Process.monitor(slow_session)
    assert :ok = HTTP.active_cancel(slow_session, "operator_cancel", [])
    assert_receive {:DOWN, ^monitor, :process, ^slow_session, :normal}, 1_000
    stop_http_server(slow_server)
  end

  if Code.ensure_loaded?(ExecutionPlane.Runtime.SettlementReceipt.V1) do
    test "settlement scopes cancellation to an attempt and preserves unverified cleanup" do
      {server, endpoint} = start_http_server(:observe_close)
      request = execution_request(endpoint, "unary")
      execution_id = request.execution_ref

      assert {:ok, session} =
               HTTP.active_start(request, self(),
                 endpoints: %{"endpoint://test" => endpoint},
                 header_policies: %{"headers://test" => %{}},
                 settlement_attempt_id: "first"
               )

      assert_receive {:http_server_request, ^server}, 1_000

      assert {:error, :unknown_handle} =
               HTTP.request_stop_v1(session, execution_id, "wrong", :user_requested, 100)

      assert {:error, :wait_timeout} =
               HTTP.request_stop_v1(session, execution_id, "first", :user_requested, 0)

      assert {:ok, :accepted} =
               HTTP.request_stop_v1(session, execution_id, "first", :user_requested, 100)

      assert {:ok, :already_requested} =
               HTTP.request_stop_v1(session, execution_id, "first", :user_requested, 100)

      assert {:ok, receipt} =
               HTTP.await_settlement_v1(session, execution_id, "first", 100)

      assert receipt.execution_id == execution_id
      assert receipt.attempt_id == "first"
      assert receipt.decision == :cancelled
      assert receipt.interrupt_ack == :accepted
      assert receipt.cleanup.status == :partial
      refute :transport_closed in Enum.map(receipt.cleanup.achieved, & &1.kind)
      assert_receive {:http_server_socket_closed, ^server, {:error, :closed}}, 1_000
    end

    test "a response already committed remains authoritative after a stop request" do
      {_server, endpoint} = start_http_server("ok")
      request = execution_request(endpoint, "unary")

      assert {:ok, session} =
               HTTP.active_start(request, self(),
                 endpoints: %{"endpoint://test" => endpoint},
                 header_policies: %{"headers://test" => %{}},
                 settlement_attempt_id: "second"
               )

      assert {:ok, %{decision: :completed, interrupt_ack: :not_requested} = receipt} =
               HTTP.await_settlement_v1(session, request.execution_ref, "second", 1_000)

      assert {:ok, {:already_decided, :completed}} =
               HTTP.request_stop_v1(
                 session,
                 request.execution_ref,
                 "second",
                 :user_requested,
                 100
               )

      assert {:ok, ^receipt} =
               HTTP.await_settlement_v1(session, request.execution_ref, "second", 100)
    end

    test "an expired receipt does not reopen the execution decision" do
      {_server, endpoint} = start_http_server("ok")
      request = execution_request(endpoint, "unary")

      assert {:ok, session} =
               HTTP.active_start(request, self(),
                 endpoints: %{"endpoint://test" => endpoint},
                 header_policies: %{"headers://test" => %{}},
                 settlement_attempt_id: "expiry",
                 settlement_retention_ms: 10
               )

      assert_receive {:http_server_response_sent, _sender}, 1_000
      assert_expired(session, request.execution_ref, 100)

      assert {:ok, {:already_decided, :completed}} =
               HTTP.request_stop_v1(
                 session,
                 request.execution_ref,
                 "expiry",
                 :user_requested,
                 100
               )
    end

    defp assert_expired(session, execution_id, tries) when tries > 0 do
      case HTTP.await_settlement_v1(session, execution_id, "expiry", 25) do
        {:error, :expired_handle} ->
          :ok

        _ ->
          Process.sleep(10)
          assert_expired(session, execution_id, tries - 1)
      end
    end

    defp assert_expired(_session, _execution_id, 0), do: flunk("receipt did not expire")
  else
    test "an older installed Core rejects opt-in settlement before HTTP dispatch" do
      request = execution_request("http://127.0.0.1:1", "unary")

      assert {:error, {:unsupported_capability, :execution_settlement}} =
               HTTP.active_start(request, self(),
                 endpoints: %{"endpoint://test" => "http://127.0.0.1:1"},
                 header_policies: %{"headers://test" => %{}},
                 settlement_attempt_id: "first"
               )
    end
  end

  test "active HTTP owner death closes the request socket and session" do
    {server, endpoint} = start_http_server(:observe_close)
    request = execution_request(endpoint, "incremental")
    test_pid = self()

    owner =
      spawn(fn ->
        result =
          HTTP.active_start(request, self(),
            endpoints: %{"endpoint://test" => endpoint},
            header_policies: %{"headers://test" => %{}}
          )

        send(test_pid, {:active_session, self(), result})

        receive do
          :finish -> :ok
        end
      end)

    on_exit(fn -> Process.exit(owner, :kill) end)
    assert_receive {:active_session, ^owner, {:ok, session}}, 1_000
    assert_receive {:http_server_request, ^server}, 1_000
    monitor = Process.monitor(session)

    Process.exit(owner, :kill)

    assert_receive {:http_server_socket_closed, ^server, {:error, :closed}}, 1_000
    assert_receive {:DOWN, ^monitor, :process, ^session, :normal}, 1_000
  end

  test "untrusted endpoint refs fail closed without an HTTP request" do
    request = execution_request("http://127.0.0.1:1", "unary")

    assert {:error, {:unknown_http_materialization, :endpoints, "endpoint://test"}} =
             HTTP.active_start(request, self(),
               endpoints: %{},
               header_policies: %{"headers://test" => %{}}
             )
  end

  defp execution_request(_endpoint, response_mode) do
    family_request =
      HTTPRequest.new(%{
        request_ref: "request://test",
        endpoint_ref: "endpoint://test",
        method: "GET",
        path: "/probe",
        header_policy_ref: "headers://test",
        response_mode: response_mode,
        idempotency_key: "test-http-request",
        deadline_at: DateTime.add(DateTime.utc_now(), 60, :second)
      })
      |> elem(1)

    admission =
      Request.new!(
        lane_id: "http",
        operation: if(response_mode == "unary", do: "http.unary", else: "http.stream"),
        payload: %{
          "family" => "http",
          "family_contract" => "execution-plane.runtime-families.v1",
          "request" => RuntimeClientGateway.encode_request(family_request)
        },
        provenance: ExecutionPlane.Provenance.direct_lower_lane_owner("active-http-test")
      )

    ExecutionRequest.new!(
      execution_ref: ExecutionPlane.ExecutionRef.new!().ref,
      admission_request: admission,
      lane_id: "http",
      operation: admission.operation,
      payload: admission.payload,
      provenance: admission.provenance
    )
  end

  defp start_http_server(response) do
    {:ok, listen} =
      :gen_tcp.listen(0, [:binary, packet: :raw, active: false, reuseaddr: true])

    {:ok, port} = :inet.port(listen)
    owner = self()

    pid =
      spawn_link(fn ->
        {:ok, socket} = :gen_tcp.accept(listen)
        {:ok, _request} = :gen_tcp.recv(socket, 0, 2_000)
        send(owner, {:http_server_request, self()})

        case response do
          :observe_close ->
            result = :gen_tcp.recv(socket, 0, 5_000)
            send(owner, {:http_server_socket_closed, self(), result})

          :hold ->
            receive do
              :stop -> :ok
            end

          body ->
            payload =
              "HTTP/1.1 200 OK\r\ncontent-length: #{byte_size(body)}\r\n" <>
                "connection: close\r\n\r\n#{body}"

            :ok = :gen_tcp.send(socket, payload)
            send(owner, {:http_server_response_sent, self()})
        end

        :gen_tcp.close(socket)
        :gen_tcp.close(listen)
      end)

    {pid, "http://127.0.0.1:#{port}"}
  end

  defp stop_http_server(server) do
    monitor = Process.monitor(server)
    send(server, :stop)

    receive do
      {:DOWN, ^monitor, :process, ^server, _reason} -> :ok
    after
      1_000 ->
        Process.exit(server, :kill)
        :ok
    end
  end
end
