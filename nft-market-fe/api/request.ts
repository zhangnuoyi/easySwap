import axios from 'axios';

const isProd = process.env.NODE_ENV === 'production';

export const request = axios.create({
    // baseURL: isProd ? '/api/v1' : 'http://nft.rcc-tec.xyz',
    baseURL: '/api/v1',
    timeout: 50000,
    headers: {
        'Content-Type': 'application/json',
    },
});

request.interceptors.request.use(config => {
    return config;
});

request.interceptors.response.use(response => {
    // 尝试返回不同可能的响应数据结构
    if (response.data && response.data.data) {
        return response.data.data;
    } else if (response.data && response.data.result) {
        return { result: response.data.result };
    } else if (response.data) {
        return response.data;
    }
    return response;
}, error => {
    // 处理响应错误
    console.error('API请求错误:', error);
    return Promise.reject(error);
});
