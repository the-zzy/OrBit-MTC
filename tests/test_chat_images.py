import base64
import unittest

from fastapi import HTTPException

from server import app

PNG = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="


class ChatImageTests(unittest.TestCase):
    def test_decode_accepts_a_png(self):
        extension, raw = app.decode_chat_image("image/png", PNG)
        self.assertEqual(extension, "png")
        self.assertTrue(raw.startswith(b"\x89PNG"))

    def test_decode_rejects_a_file_that_is_not_an_image(self):
        data = base64.b64encode(b"not-a-png-file!!").decode()
        with self.assertRaises(HTTPException) as caught:
            app.decode_chat_image("image/png", data)
        self.assertEqual(caught.exception.status_code, 400)
        self.assertIn("图片", caught.exception.detail)


if __name__ == "__main__":
    unittest.main()
