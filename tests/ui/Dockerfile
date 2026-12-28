# All browser tests in one image: Playwright, Selenium and Pylenium.
FROM mcr.microsoft.com/playwright/python:v1.63.0-noble
WORKDIR /tests

COPY requirements.txt .
RUN pip install --no-cache-dir --break-system-packages -r requirements.txt playwright==1.63.0

# Google Chrome for Selenium and Pylenium.
RUN playwright install chrome

COPY pylenium/requirements.txt pylenium/requirements.txt
RUN pip install --no-cache-dir --break-system-packages virtualenv && virtualenv /opt/pylenium \
 && /opt/pylenium/bin/pip install --no-cache-dir -r pylenium/requirements.txt

COPY . .
CMD ["./run.sh"]
