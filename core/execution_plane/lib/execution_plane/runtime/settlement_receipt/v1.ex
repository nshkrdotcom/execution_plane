defmodule ExecutionPlane.Runtime.SettlementReceipt.V1 do
  @moduledoc """
  Bounded settlement evidence for one execution attempt.

  A receipt describes observed cleanup separately from the logical decision.
  Its timestamps are wall-clock observations, not execution or cleanup budgets.
  """

  @decisions [:completed, :failed, :cancelled, :timed_out, :owner_died, :revoked]
  @statuses [:clean, :partial, :failed, :timed_out, :unsupported]
  @evidence_kinds [
    :local_worker_exit,
    :transport_closed,
    :process_tree_reaped,
    :native_job_stopped,
    :provider_stop_confirmed
  ]
  @acknowledgments [:accepted, :rejected, :unknown, :not_requested]
  @confidences [:exact, :estimated, :partial, :unknown]
  @reasons ~w(user_requested consumer_closed execution_deadline owner_died revoked
              output_overflow coordinator_lost other)

  @max_collection_size 128
  @max_string_bytes 256
  @enforce_keys [
    :execution_id,
    :attempt_id,
    :decision,
    :decided_at_ms,
    :settled_at_ms,
    :cleanup,
    :usage,
    :interrupt_ack
  ]
  @fields @enforce_keys ++ [:reason, :result_ref, :provider_finish_reason, :unresolved_children]
  defstruct @enforce_keys ++
              [:reason, :result_ref, :provider_finish_reason, unresolved_children: []]

  @type decision :: :completed | :failed | :cancelled | :timed_out | :owner_died | :revoked
  @type cleanup_status :: :clean | :partial | :failed | :timed_out | :unsupported
  @type evidence_kind ::
          :local_worker_exit
          | :transport_closed
          | :process_tree_reaped
          | :native_job_stopped
          | :provider_stop_confirmed
  @type evidence :: %{
          kind: evidence_kind(),
          attempt_id: binary(),
          resource_id: binary(),
          observer: binary(),
          observed_at_ms: non_neg_integer()
        }
  @type cleanup :: %{
          status: cleanup_status(),
          required: [evidence_kind()],
          achieved: [evidence()],
          unresolved: [binary()],
          error_codes: [binary()]
        }
  @type usage :: %{
          confidence: :exact | :estimated | :partial | :unknown,
          input_tokens: non_neg_integer() | nil,
          output_tokens: non_neg_integer() | nil
        }
  @type t :: %__MODULE__{
          execution_id: binary(),
          attempt_id: binary(),
          decision: decision(),
          reason: binary() | nil,
          decided_at_ms: non_neg_integer(),
          settled_at_ms: non_neg_integer(),
          cleanup: cleanup(),
          usage: usage(),
          interrupt_ack: :accepted | :rejected | :unknown | :not_requested,
          result_ref: binary() | nil,
          provider_finish_reason: binary() | nil,
          unresolved_children: [binary()]
        }

  @doc "Validates a native V1 receipt without coercing untrusted values."
  @spec new(map()) :: {:ok, t()} | {:error, :invalid_reply}
  def new(attrs) when is_map(attrs) do
    attrs = if is_struct(attrs, __MODULE__), do: Map.from_struct(attrs), else: attrs

    with true <- Enum.all?(Map.keys(attrs), &(&1 in @fields)),
         true <- Enum.all?(@enforce_keys, &Map.has_key?(attrs, &1)),
         receipt = struct(__MODULE__, attrs),
         true <- valid_identity?(receipt),
         true <- valid_terminal?(receipt),
         true <- valid_cleanup?(receipt.cleanup, receipt.attempt_id),
         true <- receipt.cleanup.status != :clean or receipt.unresolved_children == [],
         true <- valid_usage?(receipt.usage) do
      {:ok, receipt}
    else
      false -> {:error, :invalid_reply}
    end
  end

  def new(_attrs), do: {:error, :invalid_reply}

  @doc "Encodes a validated receipt as the string-keyed V1 wire object."
  @spec to_wire(t()) :: {:ok, map()} | {:error, :invalid_reply}
  def to_wire(%__MODULE__{} = receipt) do
    with {:ok, valid} <- new(receipt) do
      {:ok, valid |> Map.from_struct() |> Map.put(:schema_version, 1) |> encode_wire()}
    end
  end

  @doc "Decodes the bounded V1 wire object using only known keys and enum atoms."
  @spec from_wire(term()) :: {:ok, t()} | {:error, :invalid_reply}
  def from_wire(%{"schema_version" => 1} = object) do
    with {:ok, attrs} <- wire_keys(Map.delete(object, "schema_version"), @fields),
         {:ok, decision} <- wire_enum(Map.get(attrs, :decision), @decisions),
         {:ok, ack} <- wire_enum(Map.get(attrs, :interrupt_ack), @acknowledgments),
         {:ok, cleanup} <- wire_cleanup(Map.get(attrs, :cleanup)),
         {:ok, usage} <- wire_usage(Map.get(attrs, :usage)) do
      new(%{attrs | decision: decision, interrupt_ack: ack, cleanup: cleanup, usage: usage})
    end
  end

  def from_wire(_object), do: {:error, :invalid_reply}

  defp wire_cleanup(value) do
    with {:ok, attrs} <-
           wire_keys(value, [:status, :required, :achieved, :unresolved, :error_codes]),
         {:ok, status} <- wire_enum(Map.get(attrs, :status), @statuses),
         {:ok, required} <- wire_list(Map.get(attrs, :required), &wire_enum(&1, @evidence_kinds)),
         {:ok, achieved} <- wire_list(Map.get(attrs, :achieved), &wire_evidence/1) do
      {:ok, %{attrs | status: status, required: required, achieved: achieved}}
    end
  end

  defp wire_usage(value) do
    with {:ok, attrs} <- wire_keys(value, [:confidence, :input_tokens, :output_tokens]),
         {:ok, confidence} <- wire_enum(Map.get(attrs, :confidence), @confidences) do
      {:ok, %{attrs | confidence: confidence}}
    end
  end

  defp wire_evidence(value) do
    keys = [:kind, :attempt_id, :resource_id, :observer, :observed_at_ms]

    with {:ok, attrs} <- wire_keys(value, keys),
         {:ok, kind} <- wire_enum(Map.get(attrs, :kind), @evidence_kinds) do
      {:ok, %{attrs | kind: kind}}
    end
  end

  defp wire_keys(value, keys) when is_map(value) and map_size(value) <= length(keys) do
    decoded =
      for key <- keys,
          {:ok, field} <- [Map.fetch(value, Atom.to_string(key))],
          into: %{},
          do: {key, field}

    if map_size(decoded) == map_size(value), do: {:ok, decoded}, else: {:error, :invalid_reply}
  end

  defp wire_keys(_value, _keys), do: {:error, :invalid_reply}

  defp wire_enum(value, allowed) do
    case Enum.find(allowed, &(Atom.to_string(&1) == value)) do
      nil -> {:error, :invalid_reply}
      atom -> {:ok, atom}
    end
  end

  defp wire_list(values, decoder), do: wire_list(values, decoder, [], @max_collection_size)

  defp wire_list([], _decoder, acc, _remaining), do: {:ok, Enum.reverse(acc)}

  defp wire_list([value | rest], decoder, acc, remaining) when remaining > 0 do
    with {:ok, decoded} <- decoder.(value) do
      wire_list(rest, decoder, [decoded | acc], remaining - 1)
    end
  end

  defp wire_list(_values, _decoder, _acc, _remaining), do: {:error, :invalid_reply}

  defp encode_wire(nil), do: nil
  defp encode_wire(value) when is_atom(value), do: Atom.to_string(value)
  defp encode_wire(value) when is_list(value), do: Enum.map(value, &encode_wire/1)

  defp encode_wire(value) when is_map(value) do
    Map.new(value, fn {key, field} -> {Atom.to_string(key), encode_wire(field)} end)
  end

  defp encode_wire(value), do: value

  defp valid_identity?(receipt) do
    identifier?(receipt.execution_id) and identifier?(receipt.attempt_id) and
      optional_identifier?(receipt.result_ref) and
      optional_identifier?(receipt.provider_finish_reason)
  end

  defp valid_terminal?(receipt) do
    receipt.decision in @decisions and receipt.interrupt_ack in @acknowledgments and
      receipt.reason in [nil | @reasons] and nonnegative_integer?(receipt.decided_at_ms) and
      nonnegative_integer?(receipt.settled_at_ms) and
      bounded_list?(receipt.unresolved_children, &identifier?/1)
  end

  defp valid_cleanup?(cleanup, attempt_id) when map_size(cleanup) == 5 do
    with %{
           status: status,
           required: required,
           achieved: achieved,
           unresolved: unresolved,
           error_codes: errors
         } <- cleanup,
         true <- status in @statuses,
         true <- bounded_list?(required, &(&1 in @evidence_kinds)),
         true <- bounded_list?(achieved, &valid_evidence?(&1, attempt_id)),
         true <- bounded_list?(unresolved, &identifier?/1),
         true <- bounded_list?(errors, &identifier?/1) do
      status != :clean or
        (unresolved == [] and Enum.all?(required, &proved?(&1, achieved)))
    else
      _invalid -> false
    end
  end

  defp valid_cleanup?(_cleanup, _attempt_id), do: false

  defp proved?(kind, achieved), do: Enum.any?(achieved, &(&1.kind == kind))

  defp valid_evidence?(
         %{
           kind: kind,
           attempt_id: attempt_id,
           resource_id: resource_id,
           observer: observer,
           observed_at_ms: time
         } = evidence,
         attempt_id
       )
       when map_size(evidence) == 5 do
    kind in @evidence_kinds and identifier?(resource_id) and identifier?(observer) and
      nonnegative_integer?(time)
  end

  defp valid_evidence?(_evidence, _attempt_id), do: false

  defp valid_usage?(%{confidence: confidence, input_tokens: input, output_tokens: output} = usage)
       when map_size(usage) == 3 do
    confidence in @confidences and optional_count?(input) and optional_count?(output)
  end

  defp valid_usage?(_usage), do: false

  defp bounded_list?(values, validator),
    do: bounded_list?(values, validator, @max_collection_size)

  defp bounded_list?([], _validator, _remaining), do: true

  defp bounded_list?([value | rest], validator, remaining) when remaining > 0 do
    validator.(value) and bounded_list?(rest, validator, remaining - 1)
  end

  defp bounded_list?(_values, _validator, _remaining), do: false

  defp optional_identifier?(nil), do: true
  defp optional_identifier?(value), do: identifier?(value)

  defp identifier?(value) when is_binary(value) and byte_size(value) in 1..@max_string_bytes,
    do: String.valid?(value) and String.trim(value) != ""

  defp identifier?(_value), do: false

  defp optional_count?(nil), do: true
  defp optional_count?(value), do: nonnegative_integer?(value)
  defp nonnegative_integer?(value), do: is_integer(value) and value >= 0
end
