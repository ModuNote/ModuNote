#!/usr/bin/env node
import readline from 'node:readline';
import vm from 'node:vm';

function send(message) {
  process.stdout.write(`${JSON.stringify(message)}\n`);
}

function result(id, value) {
  send({ jsonrpc: '2.0', id, result: value });
}

function error(id, code, message) {
  send({ jsonrpc: '2.0', id, error: { code, message } });
}

function notify(method, params) {
  send({ jsonrpc: '2.0', method, params });
}

async function execute(id, params) {
  const executionId = String(params.executionId ?? '');
  const code = String(params.code ?? '');
  const workingDirectory = String(params.workingDirectory ?? process.cwd());
  const timeoutMs = Number(params.timeoutMs ?? 10000);
  const started = Date.now();
  const stdout = [];
  const stderr = [];
  notify('runtime.executionStarted', { executionId });
  try {
    process.chdir(workingDirectory);
    const context = {
      console: {
        log: (...values) => stdout.push(`${values.join(' ')}\n`),
        error: (...values) => stderr.push(`${values.join(' ')}\n`),
        warn: (...values) => stderr.push(`${values.join(' ')}\n`),
      },
    };
    const script = new vm.Script(code);
    const value = script.runInNewContext(context, { timeout: timeoutMs });
    if (stdout.length > 0) {
      notify('runtime.output', {
        executionId,
        stream: 'stdout',
        text: stdout.join(''),
      });
    }
    if (stderr.length > 0) {
      notify('runtime.output', {
        executionId,
        stream: 'stderr',
        text: stderr.join(''),
      });
    }
    const durationMs = Date.now() - started;
    notify('runtime.executionFinished', { executionId, exitCode: 0, durationMs });
    result(id, {
      executionId,
      exitCode: 0,
      durationMs,
      result: value === undefined ? '' : String(value),
    });
  } catch (executionError) {
    const durationMs = Date.now() - started;
    notify('runtime.output', {
      executionId,
      stream: 'stderr',
      text: `${executionError.message}\n`,
    });
    notify('runtime.executionFinished', { executionId, exitCode: 1, durationMs });
    result(id, {
      executionId,
      exitCode: 1,
      durationMs,
      result: '',
    });
  }
}

async function handle(message) {
  const { id, method, params = {} } = message;
  if (method === 'runtime.initialize' || method === 'runtime.ping') {
    result(id, { ok: true });
    return;
  }
  if (method === 'runtime.execute') {
    await execute(id, params);
    return;
  }
  if (method === 'runtime.cancel') {
    result(id, { cancelled: true });
    return;
  }
  if (method === 'runtime.dispose') {
    result(id, { disposed: true });
    process.exit(0);
  }
  error(id, -32601, `Unsupported method: ${method}`);
}

const input = readline.createInterface({
  input: process.stdin,
  crlfDelay: Number.POSITIVE_INFINITY,
});

input.on('line', (line) => {
  if (line.trim().length === 0) {
    return;
  }
  try {
    void handle(JSON.parse(line));
  } catch (parseError) {
    process.stderr.write(`Host diagnostic: ${parseError.message}\n`);
  }
});
