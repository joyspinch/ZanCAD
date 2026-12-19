"""One local OpenAI-compatible fixture. No network access outside the loopback interface."""
import json
import sys
import time
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path


class Fixture(BaseHTTPRequestHandler):
    def do_POST(self):
        assert self.path == '/v1/chat/completions'
        body = json.loads(self.rfile.read(int(self.headers['content-length'])))
        messages = body['messages']
        assert body['model'] == 'local-test' and len(messages) == 2
        assert messages[0]['role'] == 'system'
        instruction = messages[0]['content']
        if self.server.responded >= 9:
            assert 'Only counts are known' in instruction and 'Plain text only' in instruction
            count = 4 if self.server.responded == 9 else 5
            assert messages[1] == {'role': 'user', 'content': f'Before=5, after=0, moved={count}'}
            if count == 5:
                time.sleep(1.3)
            # Even a valid creation plan must remain inert in explanation mode.
            self.respond({'op': 'circle', 'x': 0, 'y': 0, 'r': 7})
            return
        if 3 <= self.server.responded < 8:
            assert 'resize' in instruction and 'roundplate' not in instruction
            assert all(value not in instruction for value in ['300', '180', '14', '25', '12', 'zcad', 'dxf', 'w*0.6', 'diameter*2', '28', '19.75', '45', 'slotAngle'])
        else:
            assert 'roundplate' in instruction
        prompt = ['create a circle with radius 7', 'delayed circle', 'rounded plate', 'change hole diameter to 18', 'change hole diameter to 18', 'change hole diameter to 18', 'change slot width to 18', 'change slot width to 18', 'draw a rectangle with two circles'][self.server.responded]
        assert messages[1] == {'role': 'user', 'content': prompt}
        if prompt == 'delayed circle':
            time.sleep(1.2)
        if prompt in ['change hole diameter to 18', 'change slot width to 18']:
            assert 'slot width' in instruction and 'diameter*2.5' not in instruction
            plan = {'op': 'resize', 'diameter': 18}
        elif prompt == 'draw a rectangle with two circles':
            assert 'steps' in instruction
            plan = {'steps': [{'op': 'rect', 'x': 0, 'y': 0, 'w': 120, 'h': 80},
                              {'op': 'circle', 'x': 20, 'y': 40, 'r': 6},
                              {'op': 'circle', 'x': 100, 'y': 40, 'r': 6}]}
        elif prompt == 'rounded plate':
            plan = {'op': 'roundplate', 'x': 0, 'y': 0, 'corner': 12,
                    'w': 300, 'h': 180, 'diameter': 14, 'margin': 25}
        else:
            plan = {'op': 'circle', 'r': 7, 'x': 0, 'y': 0}
        self.respond(plan)

    def respond(self, plan):
        message = {'role': 'assistant', 'content': json.dumps(plan)}
        data = json.dumps({'id': 'local-mock', 'object': 'chat.completion', 'model': 'local-test',
                           'choices': [{'index': 0, 'message': message, 'finish_reason': 'stop'}]}).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)
        self.server.responded += 1


with HTTPServer(('127.0.0.1', 0), Fixture) as server:
    server.timeout = 25
    server.responded = 0
    (Path(sys.argv[1]) / 'port.txt').write_text(str(server.server_port), encoding='ascii')
    for expected in range(1, 12):
        server.handle_request()
        if server.responded != expected:
            raise SystemExit(1)
