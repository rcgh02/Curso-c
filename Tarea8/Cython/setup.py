from setuptools import setup, Extension
from Cython.Build import cythonize
import numpy as np

extensions = [
    Extension(
        "TareaCythonHuffman",
        sources=["./Cython/huffmanCython.pyx"],
        language="c++",
        extra_compile_args=["-std=c++11","-march=native", "-O2"],
        define_macros=[("CYTHON_COMPILING", "1")],
    )
]


setup(
    name="./Cython/TareaCythonHuffman",
    ext_modules=cythonize(extensions),
    include_dirs=[np.get_include()]
)